# AGENTS.md - Proyecto Colegio Bernardo O'Higgins

## Descripción General

Plataforma de libro de clases digital basada en arquitectura de microservicios, consolidada en un **monorepo** para simplificar el ciclo de vida (CI/CD, versionado, builds).

Stack:
- Backend: Java 21 / Spring Boot 4.0.6 / Maven
- Frontend: React 19 / Vite / Tailwind CSS 4
- Persistencia: PostgreSQL (una BD por microservicio)
- Descubrimiento: Spring Cloud Netflix Eureka
- Gateway: Spring Cloud Gateway + Resilience4j
- Infra local: Docker Compose
- Infra cloud: AWS (RDS + ECR + ECS Fargate + ALB) con Terraform

---

## Componentes del Sistema

| Servicio | Puerto | Base de datos | URL Base | JWT | Estado |
|----------|--------|---------------|----------|-----|--------|
| user-service | 9091 | user_db | http://localhost:9091 | ✅ Genera y valida | ✅ Completo |
| academy-service | 9092 | academy_db | http://localhost:9092 | ✅ Valida JWT | ✅ Completo |
| records-service | 8083 | records_db | http://localhost:8083 | ✅ Valida JWT | ✅ Completo |
| api-gateway | 9090 | - | http://localhost:9090 | ❌ Solo enruta | ✅ Funcional (lb://) |
| bff-service | 9093 | - | http://localhost:9093 | ✅ Valida JWT | ✅ Completo |
| eureka-server | 8761 | - | http://localhost:8761 | ❌ | ✅ Server + 6 clientes integrados |
| Frontend | 5173/80 | - | http://localhost:5173 (dev) / :80 (docker) | Cookies JWT | ✅ Funcional |

---

## Topología del monorepo

```
.
├── services/
│   ├── user-service/
│   ├── academy-service/
│   ├── records-service/
│   ├── api-gateway/
│   ├── bff-service/
│   └── eureka-server/
├── Frontend/                 # React app
├── ops/
│   ├── docker-compose.yml    # Stack local completo
│   └── opencode-hooks/       # Hooks de subagentes opencode
├── terraform/
│   ├── modules/              # network, ecr, rds, secrets, ecs, alb
│   └── envs/dev/             # main.tf, variables.tf, outputs.tf
└── .github/workflows/        # build-push.yml, deploy.yml, terraform.yml
```

Cada servicio Spring Boot contiene su propio:
- `pom.xml`
- `src/main/java/`
- `src/main/resources/application.properties` (defaults dev)
- `src/main/resources/application-aws.properties` (perfil prod)
- `Dockerfile` (multi-stage, listo para ECR)
- `AGENTS.md` (específico del servicio)
- `.mvn/`, `mvnw`, `mvnw.cmd`

---

## Configuración externalizada (12-factor)

Todas las propiedades de los `application.properties` ahora leen de variables de entorno, con defaults de dev local. Para producción AWS, las variables se inyectan desde:

- **AWS Secrets Manager:** `JWT_SECRET_KEY`, `SPRING_DATASOURCE_PASSWORD`
- **Task Definition env vars:** URLs internas, nombres de host, profile

Variables clave:

| Variable | Default dev | Origen en prod |
|---|---|---|
| `SPRING_PROFILES_ACTIVE` | `default` | `aws` |
| `SPRING_DATASOURCE_URL` | jdbc:postgresql://db-fullstack3...:5432/user_db | Secrets Manager / task env |
| `SPRING_DATASOURCE_PASSWORD` | `Fullstack123.` | AWS Secrets Manager |
| `JWT_SECRET_KEY` | Base64 hardcoded | AWS Secrets Manager |
| `EUREKA_SERVER_URL` | `http://localhost:8761/eureka/` | `http://eureka-server.colegio.local:8761/eureka/` |
| `JWT_COOKIE_SECURE` | `false` | `true` (ALB HTTPS) |
| `CORS_ALLOWED_ORIGINS` | `*` | URL del ALB |
| `API_GATEWAY_URL` (BFF) | `http://api-gateway:9090` | `http://api-gateway.colegio.local:9090` |
| `BFF_SERVICE_HOST` (Frontend) | `bff-service` | `bff-service.colegio.local` |

---

## Comunicación entre servicios

| Origen | Destino | Método | Propósito |
|--------|---------|--------|-----------|
| academy-service | user-service | HTTP GET /usuarios/{id}/exists | Validar existencia de docente/estudiante |
| records-service | user-service | HTTP GET /usuarios/{id}/exists | Validar existencia de estudiante/docente |
| bff-service | api-gateway | HTTP proxy via RestTemplate | CRUD del frontend |
| Frontend | bff-service/api-gateway | HTTP via nginx proxy | UI |

### Service Discovery

Todos los microservicios (excepto eureka-server) se registran al arrancar vía `lb://SERVICE-NAME` (Eureka + Spring Cloud LoadBalancer).

- `USER-SERVICE` → 9091
- `ACADEMY-SERVICE` → 9092
- `RECORDS-SERVICE` → 8083
- `API-GATEWAY` → 9090
- `BFF-SERVICE` → 9093
- `EUREKA-SERVER` → 8761

---

## Health checks

Todos los servicios exponen:
- `GET /actuator/health` — health completo
- `GET /actuator/health/liveness` — probe liveness
- `GET /actuator/health/readiness` — probe readiness

(El Frontend expone `GET /health` que devuelve `ok\n`.)

---

## Roles y permisos

Los roles viven en `user-service` y se propagan vía JWT (`roles: ["ROLE_ADMIN", ...]`).

| Rol | Endpoints accesibles |
|-----|----------------------|
| ADMIN | Todos los CRUD + dashboard |
| DOCENTE | Calificaciones, asignaturas, registro asistencia/anotaciones |
| ESTUDIANTE | Solo lectura de sus propias notas, asistencia, anotaciones |
| APODERADO | (Sin endpoints específicos por ahora) |

---

## Build local

```bash
# Backend (cada servicio)
( cd services/user-service && ./mvnw clean package )
( cd services/academy-service && ./mvnw clean package )
( cd services/records-service && ./mvnw clean package )
( cd services/api-gateway && ./mvnw clean package )
( cd services/bff-service && ./mvnw clean package )
( cd services/eureka-server && ./mvnw clean package )

# Frontend
( cd Frontend && npm install && npm run build )

# Stack completo con docker-compose
( cd ops && docker compose up --build )
```

---

## Convenciones de código

1. **Comentarios en español** en todo el código
2. **Backend:** arquitectura por capas (Controller → Service → Repository → DB)
3. **DTOs** para requests/responses
4. **Migraciones** con Flyway (user) o Liquibase (academy, records). Nunca `ddl-auto=create/update`
5. **Frontend:** componentes funcionales, Axios con `withCredentials: true`
6. **No agregar Spring Security / JWT / Kafka / RabbitMQ sin autorización explícita**
7. **No cambiar versiones de dependencias ni estructura base sin autorización**

---

## Despliegue a AWS (resumen)

1. `terraform apply` desde `terraform/envs/dev` crea:
   - VPC, subnets, NAT, ALB, ACM
   - RDS (o reusa el existente)
   - ECR repos (6)
   - ECS Cluster Fargate + 6 Task Definitions + 6 Services
   - Secrets Manager: JWT + DB passwords
2. GitHub Actions (`build-push.yml`):
   - Detecta qué servicio cambió
   - Build + push a ECR con tag SHA y `latest`
3. GitHub Actions (`deploy.yml`):
   - Renderiza nueva Task Definition
   - `aws ecs update-service --force-new-deployment`
   - Espera servicios estables
   - Smoke test contra el ALB

Más detalles en la documentación de cada fase.
