# Terraform — Infraestructura AWS

Infraestructura como código para desplegar la plataforma del Colegio Bernardo O'Higgins en AWS.

## Estructura

```
terraform/
├── modules/                  # Módulos reutilizables
│   ├── network/              # VPC, subnets, NAT, SGs
│   ├── ecr/                  # Repositorios de imágenes
│   ├── secrets/              # AWS Secrets Manager (DB + JWT)
│   ├── rds/                  # Security groups de RDS (usa RDS existente en lab)
│   ├── ecs/                  # Cluster, task definitions, services
│   └── alb/                  # Application Load Balancer + target groups
└── envs/
    └── dev/                  # Entorno dev (optimizado para AWS Academy Lab)
```

## Quick start (entorno dev)

```bash
cd terraform/envs/dev
cp terraform.tfvars.example terraform.tfvars
# Editar terraform.tfvars (lab_role_arn, lab_owner)
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

Más detalles en [`envs/dev/README.md`](envs/dev/README.md).

## Compatibilidad con AWS Academy Learner Lab

El módulo está configurado para funcionar con **LabRole** y las restricciones típicas de un lab:

- ✅ Usa VPC por defecto (no requiere crear nueva)
- ✅ NAT Gateway opcional (puede no estar habilitado en lab)
- ✅ Usa RDS existente (no se crea uno nuevo)
- ✅ Soporta LabRole como execution/task role
- ✅ HTTP only por defecto (HTTPS opcional)
- ✅ Backend S3 comentado (usa state local)

## Costos estimados (producción real)

| Recurso | Costo mensual aprox |
|---|---|
| NAT Gateway (1) | $32 |
| ALB | $22 |
| ECS Fargate (6 tasks × 0.5 vCPU × 1GB) | $30 |
| CloudWatch Logs (10GB) | $5 |
| Secrets Manager (3 secrets) | $1.2 |
| ECR (50GB) | $5 |
| **Total dev** | **~$100/mes** |
| + RDS (db.t4g.micro single-AZ) | +$15 |
| + Data transfer | +$5 |

**Importante**: en AWS Academy Lab los recursos se destruyen al expirar el lab. No se incurre en costo real.
