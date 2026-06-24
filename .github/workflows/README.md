# GitHub Actions Workflows

Este directorio contiene los workflows de CI/CD del monorepo del Colegio Bernardo O'Higgins.

## Workflows

| Archivo | Trigger | Función |
|---|---|---|
| `build-push.yml` | `push` a `main` o `workflow_dispatch` | Compila, testea y publica imágenes Docker de los servicios modificados a ECR |
| `deploy.yml` | `workflow_dispatch` (manual) | Fuerza nuevo deploy en ECS y ejecuta smoke tests contra el ALB |
| `terraform.yml` | `push`/`pull_request` a `terraform/**` | `fmt` + `validate` + `plan` + `apply` |
| `pr-checks.yml` | `pull_request` a `main` | Compila y testea los servicios modificados |

## Secrets de GitHub requeridos

Ir a **Settings → Secrets and variables → Actions → New repository secret**:

| Secret | Descripción | Ejemplo |
|---|---|---|
| `AWS_ACCESS_KEY_ID` | AWS access key del lab (cambia cada sesión) | `ASIA...` |
| `AWS_SECRET_ACCESS_KEY` | AWS secret key | `wJalr...` |
| `AWS_SESSION_TOKEN` | Token STS temporal (solo para lab) | `FwoGZ...` |

> ⚠️ **Importante para AWS Academy Lab**: las credenciales `ASIA...` expiran cada ~4 horas. Necesitarás actualizarlas antes de cada deploy, o migrar a OIDC para producción.

## Variables de GitHub (opcional)

Ir a **Settings → Secrets and variables → Actions → Variables → New variable**:

| Variable | Descripción | Default |
|---|---|---|
| `AWS_REGION` | Región AWS | `us-east-1` |

## Configurar protección de environment (recomendado)

Ir a **Settings → Environments → New environment → `dev`**:
- Marcar "Required reviewers" para el job de `deploy` y `apply`
- Esto previene deploys accidentales

## Configurar backend de Terraform (opcional)

Por defecto, el state de Terraform se guarda localmente. Para trabajo en equipo:

1. Crear bucket S3:
   ```bash
   aws s3 mb s3://colegio-tfstate-dev
   aws s3api put-bucket-versioning --bucket colegio-tfstate-dev --versioning-configuration Status=Enabled
   ```

2. Crear tabla DynamoDB para lock:
   ```bash
   aws dynamodb create-table \
     --table-name colegio-tfstate-lock \
     --attribute-definitions AttributeName=LockID,AttributeType=S \
     --key-schema AttributeName=LockID,KeyType=HASH \
     --provisioned-throughput ReadCapacityUnits=5,WriteCapacityUnits=5
   ```

3. Descomentar el bloque `backend "s3"` en `terraform/envs/dev/backend.tf`

## Migrar a OIDC (para producción real)

OIDC permite que GitHub Actions asuma un rol IAM sin necesidad de access keys:

1. Crear OIDC provider en IAM:
   ```json
   {
     "Version": "2012-10-17",
     "Statement": [{
       "Effect": "Allow",
       "Principal": { "Federated": "arn:aws:iam::ACCOUNT:oidc-provider/token.actions.githubusercontent.com" },
       "Action": "sts:AssumeRoleWithWebIdentity",
       "Condition": {
         "StringEquals": { "token.actions.githubusercontent.com:aud": "sts.amazonaws.com" },
         "StringLike": { "token.actions.githubusercontent.com:sub": "repo:ORG/REPO:ref:refs/heads/main" }
       }
     }]
   }
   ```

2. Crear un rol IAM con permisos (ECR push, ECS update, etc.) y el trust policy de arriba

3. Reemplazar en todos los workflows:
   ```yaml
   - name: Configurar AWS
     uses: aws-actions/configure-aws-credentials@v4
     with:
       role-to-assume: arn:aws:iam::ACCOUNT:role/github-actions-deploy
       aws-region: us-east-1
   ```

4. Eliminar los 3 secrets de AWS keys

## Flujo end-to-end

```
1. Push a main
   ↓
2. pr-checks (si es PR) - tests por servicio
   ↓
3. build-push - compila y pushea a ECR solo servicios cambiados
   ↓
4. notify-deploy - dispara workflow deploy con image_tag=commit_sha
   ↓
5. deploy - actualiza ECS task definitions + force new deployment
   ↓
6. deploy - espera services-stable + smoke tests
```

## Para el lab (workflow simplificado)

Si solo quieres desplegar manualmente:

1. Ve a Actions → "Build and Push" → Run workflow
2. Espera a que termine (verás 7 jobs si se construyen todos)
3. Ve a Actions → "Deploy to ECS" → Run workflow
   - `image_tag`: `latest` (o el SHA que pusiste)
4. Verifica que los smoke tests pasen

## Troubleshooting

### "Error: Cannot perform more than 1 operation in ecs"
- AWS Academy Lab tiene throttling estricto. Espera 1-2 minutos entre comandos.

### "Image not found in ECR"
- Asegúrate de que `image_tag` en deploy.yml coincide con el tag pusheado.

### "Service keeps restarting"
- Ve a CloudWatch → Log groups → /ecs/colegio-<service>
- Revisa los logs para ver el error (típicamente: no puede conectar a RDS o Eureka).

### "LabRole cannot assume role"
- En AWS Academy, LabRole no puede ser asumido por otros servicios. Si necesitas permisos adicionales, debes crearlos en el módulo `ecs` con `var.use_execution_role_arn = ""` (crea rol nuevo) y darle permisos manualmente.
