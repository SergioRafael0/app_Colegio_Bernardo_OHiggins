# Colegio Bernardo O'Higgins — Plataforma Libro de Clases Digital

Monorepo que contiene todos los microservicios, frontend e infraestructura del Colegio Bernardo O'Higgins.

## Estructura del monorepo

```
.
├── services/
│   ├── user-service/         # CRUD usuarios + auth JWT (puerto 9091)
│   ├── academy-service/      # Cursos, asignaturas, matrículas, calificaciones (9092)
│   ├── records-service/      # Asistencias y anotaciones (8083)
│   ├── api-gateway/          # Spring Cloud Gateway + Resilience4j (9090)
│   ├── bff-service/          # Backend For Frontend (9093)
│   └── eureka-server/        # Spring Cloud Netflix Eureka (8761)
├── Frontend/                 # React 19 + Vite + Tailwind
├── ops/
│   ├── docker-compose.yml    # Stack local completo
│   └── opencode-hooks/       # Hooks de subagentes opencode
├── terraform/
│   ├── modules/              # Módulos reutilizables
│   └── envs/dev/             # Entorno dev
├── .github/workflows/        # GitHub Actions
└── AGENTS.md                 # Documentación raíz
```

## Stack

- **Backend:** Java 21, Spring Boot 4.0.6, Maven, PostgreSQL, Eureka, Resilience4j
- **Frontend:** React 19, Vite 8, Tailwind CSS 4, Vitest
- **Infra:** Docker, AWS (RDS + ECR + ECS + ALB), Terraform, GitHub Actions

## Inicio rápido (local con docker-compose)

```bash
cd ops
JWT_SECRET_KEY=tu-clave-secreta docker compose up --build
```

Servicios disponibles:

| URL | Servicio |
|---|---|
| http://localhost:8761 | Eureka dashboard |
| http://localhost:9090 | API Gateway |
| http://localhost:9091 | User Service |
| http://localhost:9092 | Academy Service |
| http://localhost:8083 | Records Service |
| http://localhost:9093 | BFF Service |
| http://localhost:80 | Frontend |

## Tests

Cada servicio tiene su propio `./mvnw test`. Desde la raíz:

```bash
# Backend
( cd services/user-service && ./mvnw test )
( cd services/academy-service && ./mvnw test )
( cd services/records-service && ./mvnw test )
( cd services/api-gateway && ./mvnw test )
( cd services/bff-service && ./mvnw test )

# Frontend
( cd Frontend && npm test )
```

## Despliegue a AWS

```bash
cd terraform/envs/dev
terraform init
terraform plan
terraform apply
```

Más detalles en [AGENTS.md](./AGENTS.md).
