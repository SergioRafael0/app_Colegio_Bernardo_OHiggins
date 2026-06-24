terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.50"
    }
  }
}

variable "project" {
  type        = string
  description = "Nombre del proyecto"
}

variable "environment" {
  type        = string
  description = "Entorno (dev, prod)"
}

variable "aws_region" {
  type        = string
  description = "Región AWS"
}

variable "vpc_id" {
  type = string
}

variable "private_subnet_ids" {
  type        = list(string)
  description = "Subnets privadas donde corren las tasks ECS"
}

variable "ecs_tasks_security_group_id" {
  type = string
}

variable "rds_endpoint" {
  type        = string
  description = "Endpoint del RDS (host:port) - se inyecta como env var"
}

variable "rds_db_name_user" {
  type        = string
  description = "Nombre de la BD para user-service"
  default     = "user_db"
}

variable "rds_db_name_academy" {
  type    = string
  default = "academy_db"
}

variable "rds_db_name_records" {
  type    = string
  default = "records_db"
}

variable "rds_username" {
  type    = string
  default = "postgres"
}

variable "db_user_secret_arn" {
  type        = string
  description = "ARN del secreto con credenciales de BD"
}

variable "jwt_secret_arn" {
  type        = string
  description = "ARN del secreto con JWT key"
}

variable "ecr_repository_urls" {
  type        = map(string)
  description = "URLs de los repos ECR por servicio (frontend, user-service, etc.)"
}

variable "ecr_registry" {
  type        = string
  description = "Registry ECR (account.dkr.ecr.region.amazonaws.com)"
}

variable "image_tag" {
  type        = string
  default     = "latest"
  description = "Tag de las imágenes a desplegar"
}

variable "use_execution_role_arn" {
  type        = string
  description = "ARN de un rol IAM existente (ej. LabRole) para usar como task execution role. Si se setea, no se crea el rol."
  default     = ""
}

variable "use_task_role_arn" {
  type        = string
  description = "ARN de un rol IAM existente (ej. LabRole) para usar como task role. Si se setea, no se crea el rol."
  default     = ""
}

variable "alb_target_group_frontend_arn" {
  type        = string
  description = "ARN del target group del frontend (vacio si no se quiere registrar)"
  default     = ""
}

variable "alb_target_group_api_arn" {
  type        = string
  description = "ARN del target group del api-gateway (vacio si no se quiere registrar)"
  default     = ""
}

variable "alb_security_group_id" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

locals {
  common_tags = merge(
    var.tags,
    {
      Project     = var.project
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  )

  cloudmap_namespace = "colegio.local"

  services = {
    eureka-server = {
      container_port = 8761
      cpu            = 256
      memory         = 512
      desired_count  = 1
      essential      = true
      depends_on     = []
      env_extra      = {}
      register_alb   = false
    }
    user-service = {
      container_port = 9091
      cpu            = 512
      memory         = 1024
      desired_count  = 2
      essential      = true
      depends_on     = ["eureka-server"]
      env_extra = {
        SPRING_DATASOURCE_URL      = "jdbc:postgresql://${var.rds_endpoint}/${var.rds_db_name_user}"
        SPRING_DATASOURCE_USERNAME = var.rds_username
      }
      register_alb = false
    }
    academy-service = {
      container_port = 9092
      cpu            = 512
      memory         = 1024
      desired_count  = 2
      essential      = true
      depends_on     = ["eureka-server"]
      env_extra = {
        SPRING_DATASOURCE_URL      = "jdbc:postgresql://${var.rds_endpoint}/${var.rds_db_name_academy}"
        SPRING_DATASOURCE_USERNAME = var.rds_username
      }
      register_alb = false
    }
    records-service = {
      container_port = 8083
      cpu            = 512
      memory         = 1024
      desired_count  = 2
      essential      = true
      depends_on     = ["eureka-server"]
      env_extra = {
        SPRING_DATASOURCE_URL      = "jdbc:postgresql://${var.rds_endpoint}/${var.rds_db_name_records}"
        SPRING_DATASOURCE_USERNAME = var.rds_username
      }
      register_alb = false
    }
    api-gateway = {
      container_port = 9090
      cpu            = 512
      memory         = 1024
      desired_count  = 2
      essential      = true
      depends_on     = ["user-service", "academy-service", "records-service", "eureka-server"]
      env_extra      = {}
      register_alb   = false
    }
    bff-service = {
      container_port = 9093
      cpu            = 512
      memory         = 1024
      desired_count  = 2
      essential      = true
      depends_on     = ["api-gateway"]
      env_extra      = {}
      register_alb   = false
    }
    frontend = {
      container_port = 80
      cpu            = 256
      memory         = 512
      desired_count  = 2
      essential      = true
      depends_on     = ["bff-service", "api-gateway"]
      env_extra      = {}
      register_alb   = true
    }
  }
}

resource "aws_service_discovery_private_dns_namespace" "main" {
  name        = local.cloudmap_namespace
  description = "Namespace para service discovery interno del colegio"
  vpc         = var.vpc_id

  tags = local.common_tags
}

resource "aws_service_discovery_service" "main" {
  for_each = local.services

  name = each.key

  dns_config {
    namespace_id = aws_service_discovery_private_dns_namespace.main.id

    dns_records {
      ttl  = 10
      type = "A"
    }

    routing_policy = "MULTIVALUE"
  }

  health_check_custom_config {
    failure_threshold = 1
  }

  tags = merge(local.common_tags, { Name = "${var.project}-${each.key}" })
}

resource "aws_iam_role" "task_execution" {
  count = var.use_execution_role_arn == "" ? 1 : 0
  name  = "${var.project}-${var.environment}-ecs-task-exec-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = local.common_tags
}

resource "aws_iam_role_policy_attachment" "task_execution_managed" {
  count      = var.use_execution_role_arn == "" ? 1 : 0
  role       = aws_iam_role.task_execution[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy" "task_execution_secrets" {
  count = var.use_execution_role_arn == "" ? 1 : 0
  name  = "${var.project}-${var.environment}-task-exec-secrets"
  role  = aws_iam_role.task_execution[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
        ]
        Resource = [
          var.db_user_secret_arn,
          var.jwt_secret_arn,
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
        ]
        Resource = "arn:aws:logs:${var.aws_region}:*:log-group:/ecs/${var.project}-*:log-stream:*"
      }
    ]
  })
}

resource "aws_iam_role" "task" {
  count = var.use_task_role_arn == "" ? 1 : 0
  name  = "${var.project}-${var.environment}-ecs-task-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = local.common_tags
}

resource "aws_cloudwatch_log_group" "main" {
  for_each = local.services

  name              = "/ecs/${var.project}-${each.key}"
  retention_in_days = var.environment == "prod" ? 30 : 7

  tags = local.common_tags
}

resource "aws_ecs_cluster" "main" {
  name = "${var.project}-${var.environment}-cluster"

  setting {
    name  = "containerInsights"
    value = var.environment == "prod" ? "enabled" : "disabled"
  }

  tags = merge(local.common_tags, { Name = "${var.project}-${var.environment}-cluster" })
}

resource "aws_ecs_task_definition" "main" {
  for_each = local.services

  family                   = "${var.project}-${each.key}"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = each.value.cpu
  memory                   = each.value.memory
  execution_role_arn       = var.use_execution_role_arn != "" ? var.use_execution_role_arn : aws_iam_role.task_execution[0].arn
  task_role_arn            = var.use_task_role_arn != "" ? var.use_task_role_arn : aws_iam_role.task[0].arn

  container_definitions = jsonencode([
    {
      name      = each.key
      image     = "${var.ecr_registry}/${var.ecr_repository_urls[each.key]}:${var.image_tag}"
      essential = each.value.essential

      portMappings = [
        {
          containerPort = each.value.container_port
          hostPort      = each.value.container_port
          protocol      = "tcp"
        }
      ]

      environment = concat(
        [
          { name = "SPRING_PROFILES_ACTIVE", value = "aws" },
          { name = "SERVER_PORT", value = tostring(each.value.container_port) },
          { name = "EUREKA_SERVER_URL", value = "http://eureka-server.${local.cloudmap_namespace}:8761/eureka/" },
          { name = "EUREKA_INSTANCE_HOSTNAME", value = "${each.key}.${local.cloudmap_namespace}" },
          { name = "EUREKA_PREFER_IP", value = "false" },
          { name = "CORS_ALLOWED_ORIGINS", value = "*" },
        ],
        [for k, v in each.value.env_extra : { name = k, value = v }]
      )

      secrets = [
        {
          name      = "JWT_SECRET_KEY"
          valueFrom = var.jwt_secret_arn
        },
        {
          name      = "SPRING_DATASOURCE_PASSWORD"
          valueFrom = var.db_user_secret_arn
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.main[each.key].name
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "ecs"
        }
      }

      healthCheck = {
        command     = ["CMD-SHELL", each.key == "frontend" ? "wget -qO- http://localhost/health || exit 1" : "wget -qO- http://localhost:${each.value.container_port}/actuator/health || exit 1"]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 60
      }
    }
  ])

  tags = local.common_tags
}

resource "aws_security_group" "service" {
  for_each = local.services

  name        = "${var.project}-${var.environment}-${each.key}-sg"
  description = "SG para servicio ${each.key}"
  vpc_id      = var.vpc_id

  ingress {
    from_port       = each.value.container_port
    to_port         = each.value.container_port
    protocol        = "tcp"
    security_groups = compact([var.alb_security_group_id])
  }

  ingress {
    from_port = 0
    to_port   = 0
    protocol  = "-1"
    self      = true
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_tags, { Name = "${var.project}-${each.key}-sg" })
}

resource "aws_ecs_service" "main" {
  for_each = local.services

  name                   = "${var.project}-${each.key}"
  cluster                = aws_ecs_cluster.main.id
  task_definition        = aws_ecs_task_definition.main[each.key].arn
  desired_count          = each.value.desired_count
  launch_type            = "FARGATE"
  platform_version       = "LATEST"
  enable_execute_command = var.environment != "prod"

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  network_configuration {
    subnets          = var.private_subnet_ids
    security_groups  = [aws_security_group.service[each.key].id]
    assign_public_ip = false
  }

  service_registries {
    registry_arn = aws_service_discovery_service.main[each.key].arn
  }

  dynamic "load_balancer" {
    for_each = (each.key == "frontend" && var.alb_target_group_frontend_arn != "") || (each.key == "api-gateway" && var.alb_target_group_api_arn != "") ? [1] : []
    content {
      target_group_arn = each.key == "frontend" ? var.alb_target_group_frontend_arn : var.alb_target_group_api_arn
      container_name   = each.key
      container_port   = each.value.container_port
    }
  }

  depends_on = [
    aws_iam_role_policy_attachment.task_execution_managed,
    aws_iam_role_policy.task_execution_secrets,
    aws_cloudwatch_log_group.main,
  ]

  tags = local.common_tags

  lifecycle {
    ignore_changes = [
      task_definition,
      desired_count,
    ]
  }
}

output "cluster_id" {
  value = aws_ecs_cluster.main.id
}

output "cluster_arn" {
  value = aws_ecs_cluster.main.arn
}

output "cluster_name" {
  value = aws_ecs_cluster.main.name
}

output "service_names" {
  value = { for k, v in aws_ecs_service.main : k => v.name }
}

output "service_arns" {
  value = { for k, v in aws_ecs_service.main : k => v.id }
}

output "cloudmap_namespace_id" {
  value = aws_service_discovery_private_dns_namespace.main.id
}

output "cloudmap_namespace_name" {
  value = aws_service_discovery_private_dns_namespace.main.name
}

output "task_execution_role_arn" {
  value = var.use_execution_role_arn != "" ? var.use_execution_role_arn : aws_iam_role.task_execution[0].arn
}

output "task_role_arn" {
  value = var.use_task_role_arn != "" ? var.use_task_role_arn : aws_iam_role.task[0].arn
}
