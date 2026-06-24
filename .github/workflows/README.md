# GitHub Actions

Este directorio contiene los workflows del monorepo.

## Workflows planeados

| Archivo | Trigger | Función |
|---|---|---|
| `build-push.yml` | push a main (paths filter) | Build + push a ECR por servicio cambiado |
| `deploy.yml` | workflow_run de build-push | Update task definition + ECS force-new-deployment + smoke tests |
| `terraform.yml` | push a terraform/** | terraform fmt + validate + plan + apply |
| `pr-checks.yml` | pull_request | Compilación y tests de cada servicio modificado |

## Secrets requeridos (GitHub → Settings → Secrets)

- `AWS_ROLE_TO_ASSUME` — ARN del rol IAM para OIDC
- `AWS_REGION` — región AWS (ej. `us-east-1`)
- `ECR_REGISTRY` — `<account-id>.dkr.ecr.<region>.amazonaws.com`

Más detalles en `terraform/envs/dev/README.md` cuando se cree.
