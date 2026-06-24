# Terraform — Entorno dev (AWS Academy Learner Lab)

Configuración optimizada para **AWS Academy Learner Lab** usando **LabRole**.

## Pre-requisitos

1. Haber iniciado el lab en AWS Academy
2. Tener las **AWS CLI credentials** del lab configuradas localmente
3. Terraform >= 1.5.0 instalado

## Setup inicial

```bash
# 1. Configurar credenciales del lab
# (Click en "AWS Details" → "Show" → copiar en ~/.aws/credentials o usar export)
export AWS_ACCESS_KEY_ID="ASIA..."
export AWS_SECRET_ACCESS_KEY="..."
export AWS_SESSION_TOKEN="..."
export AWS_REGION="us-east-1"

# 2. Obtener el ARN de LabRole
aws sts get-caller-identity
# Buscar el LabRole en IAM, su ARN será:
# arn:aws:iam::<ACCOUNT_ID>:role/LabRole

# 3. Obtener VPC por defecto
aws ec2 describe-vpcs --filters "Name=isDefault,Values=true" --query "Vpcs[0].VpcId"
```

## Configurar variables

```bash
cd terraform/envs/dev
cp terraform.tfvars.example terraform.tfvars
# Editar terraform.tfvars y completar:
#   - lab_owner (tu email)
#   - lab_role_arn (ARN del LabRole)
```

## Aplicar infraestructura

```bash
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

## Outputs importantes

Después de aplicar, revisa:

```bash
terraform output
```

- `alb_dns_name` → URL pública del frontend (http://<dns>)
- `ecs_cluster_name` → nombre del cluster
- `ecr_repository_urls` → URLs de los repos ECR
- `service_names` → nombres de los ECS services

## Desplegar imágenes

Después de que `terraform apply` haya creado el cluster y los repos ECR, sube las imágenes desde GitHub Actions o manualmente:

```bash
# Login en ECR
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin <ACCOUNT>.dkr.ecr.us-east-1.amazonaws.com

# Build y push de cada servicio
for service in user-service academy-service records-service api-gateway bff-service eureka-server frontend; do
  case $service in
    frontend) context="Frontend" ;;
    *) context="services/$service" ;;
  esac
  docker build -t colegio/$service:latest $context
  docker tag colegio/$service:latest <ACCOUNT>.dkr.ecr.us-east-1.amazonaws.com/colegio/$service:latest
  docker push <ACCOUNT>.dkr.ecr.us-east-1.amazonaws.com/colegio/$service:latest
done
```

## Forzar nuevo deploy

```bash
aws ecs update-service --cluster colegio-dev-cluster --service colegio-frontend --force-new-deployment
# Repetir para cada servicio
```

## Destruir (al final del lab)

```bash
terraform destroy
```

**Importante**: destruye antes de que termine el lab o perderás acceso a los recursos.

## Troubleshooting

### "LabRole no tiene permisos para ECS"
- Verifica que `lab_role_arn` apunta al rol correcto
- Algunos labs no permiten que asumas roles. En ese caso, debes crear un rol nuevo y darle permisos (lo que requiere admin).

### "Cannot create NAT Gateway"
- Confirma que `create_nat_gateway = false` en tu `terraform.tfvars`
- En labs, NAT puede estar deshabilitado o tener costo extra

### "RDS connection refused"
- Verifica que el SG de las tasks ECS permite egress al puerto 5432
- El SG `colegio-dev-rds-sg` debe permitir 5432 desde `colegio-dev-ecs-tasks-sg`
- Si usas RDS existente, su SG debe permitir el tráfico desde la VPC del lab

### "Service keeps restarting"
- Revisa los logs en CloudWatch: `/ecs/colegio-<service>`
- Verifica que las imágenes se subieron correctamente a ECR
- Confirma que las variables de entorno (EUREKA_SERVER_URL, RDS endpoint) son correctas
