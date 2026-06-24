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

variable "services" {
  type        = list(string)
  description = "Lista de nombres de servicios (serán los nombres de los repos ECR)"
  default = [
    "user-service",
    "academy-service",
    "records-service",
    "api-gateway",
    "bff-service",
    "eureka-server",
    "frontend",
  ]
}

variable "image_tag_mutability" {
  type        = string
  description = "MUTABLE o IMMUTABLE"
  default     = "IMMUTABLE"
}

variable "scan_on_push" {
  type        = bool
  description = "Escanear imágenes en push"
  default     = true
}

variable "max_image_count" {
  type        = number
  description = "Máximo de imágenes a retener por repo"
  default     = 10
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
}

resource "aws_ecr_repository" "services" {
  for_each = toset(var.services)

  name                 = "${var.project}/${each.value}"
  image_tag_mutability = var.image_tag_mutability

  image_scanning_configuration {
    scan_on_push = var.scan_on_push
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = merge(local.common_tags, { Name = "${var.project}-${each.value}" })
}

resource "aws_ecr_lifecycle_policy" "services" {
  for_each = aws_ecr_repository.services

  repository = each.value.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Mantener solo las últimas ${var.max_image_count} imágenes"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = var.max_image_count
        }
        action = {
          type = "expire"
        }
      },
      {
        rulePriority = 2
        description  = "Eliminar imágenes untagged de más de 1 día"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 1
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}

output "repository_arns" {
  value = { for k, v in aws_ecr_repository.services : k => v.arn }
}

output "repository_urls" {
  value = { for k, v in aws_ecr_repository.services : k => v.repository_url }
}

output "repository_names" {
  value = { for k, v in aws_ecr_repository.services : k => v.name }
}
