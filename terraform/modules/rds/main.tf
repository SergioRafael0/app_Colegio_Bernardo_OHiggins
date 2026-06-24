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

variable "vpc_id" {
  type        = string
  description = "ID de la VPC donde reside el RDS"
}

variable "ecs_tasks_security_group_id" {
  type        = string
  description = "ID del SG de las tasks ECS (autorizado a conectar al RDS)"
}

variable "existing_rds_endpoint" {
  type        = string
  description = "Si el RDS ya existe, su endpoint (ej. db-fullstack3.xxx.us-east-1.rds.amazonaws.com:5432). Si se setea, no se crea un RDS nuevo."
  default     = ""
}

variable "create_new_rds" {
  type        = bool
  description = "Crear un nuevo RDS o usar el existente"
  default     = false
}

variable "db_name" {
  type        = string
  description = "Nombre de la BD inicial"
  default     = "postgres"
}

variable "db_engine_version" {
  type    = string
  default = "16.4"
}

variable "db_instance_class" {
  type    = string
  default = "db.t4g.micro"
}

variable "db_allocated_storage" {
  type    = number
  default = 20
}

variable "db_username" {
  type      = string
  default   = "postgres"
  sensitive = true
}

variable "db_password" {
  type      = string
  default   = ""
  sensitive = true
}

variable "private_subnet_ids" {
  type        = list(string)
  description = "Subnets privadas para colocar el RDS"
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

resource "aws_security_group" "rds" {
  name        = "${var.project}-${var.environment}-rds-sg"
  description = "SG para RDS PostgreSQL - permite 5432 desde ECS tasks"
  vpc_id      = var.vpc_id

  ingress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [var.ecs_tasks_security_group_id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_tags, { Name = "${var.project}-${var.environment}-rds-sg" })
}

resource "aws_db_subnet_group" "main" {
  count      = var.create_new_rds ? 1 : 0
  name       = "${var.project}-${var.environment}-rds-subnets"
  subnet_ids = var.private_subnet_ids

  tags = merge(local.common_tags, { Name = "${var.project}-${var.environment}-rds-subnets" })
}

resource "aws_db_instance" "main" {
  count = var.create_new_rds ? 1 : 0

  identifier                = "${var.project}-${var.environment}-postgres"
  engine                    = "postgres"
  engine_version            = var.db_engine_version
  instance_class            = var.db_instance_class
  allocated_storage         = var.db_allocated_storage
  max_allocated_storage     = 100
  storage_type              = "gp3"
  db_name                   = var.db_name
  username                  = var.db_username
  password                  = var.db_password
  db_subnet_group_name      = aws_db_subnet_group.main[0].name
  vpc_security_group_ids    = [aws_security_group.rds.id]
  backup_retention_period   = var.environment == "prod" ? 7 : 1
  skip_final_snapshot       = var.environment != "prod"
  final_snapshot_identifier = var.environment == "prod" ? "${var.project}-${var.environment}-final" : null
  publicly_accessible       = false
  multi_az                  = var.environment == "prod"
  deletion_protection       = var.environment == "prod"

  tags = merge(local.common_tags, { Name = "${var.project}-${var.environment}-postgres" })
}

locals {
  rds_endpoint = var.create_new_rds ? aws_db_instance.main[0].address : var.existing_rds_endpoint
}

output "rds_endpoint" {
  value       = local.rds_endpoint
  description = "Endpoint del RDS (hostname:port)"
}

output "rds_security_group_id" {
  value = aws_security_group.rds.id
}
