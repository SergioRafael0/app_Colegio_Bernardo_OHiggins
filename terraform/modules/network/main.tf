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
  description = "Nombre del proyecto (usado en tags y nombres de recursos)"
}

variable "environment" {
  type        = string
  description = "Entorno (dev, prod)"
}

variable "use_default_vpc" {
  type        = bool
  description = "Usar la VPC por defecto en lugar de crear una nueva (útil para AWS Academy Lab)"
  default     = false
}

variable "default_vpc_id" {
  type        = string
  description = "ID de la VPC por defecto (requerido si use_default_vpc=true)"
  default     = ""
}

variable "vpc_cidr" {
  type        = string
  description = "CIDR block para la VPC"
  default     = "10.0.0.0/16"
}

variable "azs" {
  type        = list(string)
  description = "Availability Zones a usar (mínimo 2)"
  default     = ["us-east-1a", "us-east-1b"]
}

variable "public_subnet_cidrs" {
  type        = list(string)
  description = "CIDRs para las subnets públicas (1 por AZ)"
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_subnet_cidrs" {
  type        = list(string)
  description = "CIDRs para las subnets privadas (1 por AZ)"
  default     = ["10.0.10.0/24", "10.0.20.0/24"]
}

variable "create_nat_gateway" {
  type        = bool
  description = "Crear NAT Gateway. Útil en labs donde NAT puede estar restringido. Si es false, las subnets privadas no tienen salida a internet."
  default     = true
}

variable "tags" {
  type        = map(string)
  description = "Tags adicionales para todos los recursos"
  default     = {}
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

  vpc_id = var.use_default_vpc ? var.default_vpc_id : aws_vpc.main[0].id
}

data "aws_vpc" "default" {
  count = var.use_default_vpc ? 1 : 0
  id    = var.default_vpc_id
}

data "aws_subnets" "default_public" {
  count = var.use_default_vpc ? 1 : 0
  filter {
    name   = "vpc-id"
    values = [var.default_vpc_id]
  }
}

data "aws_subnets" "default_private" {
  count = var.use_default_vpc ? 1 : 0
  filter {
    name   = "vpc-id"
    values = [var.default_vpc_id]
  }
}

resource "aws_vpc" "main" {
  count                = var.use_default_vpc ? 0 : 1
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(local.common_tags, { Name = "${var.project}-${var.environment}-vpc" })
}

resource "aws_internet_gateway" "main" {
  count  = var.use_default_vpc ? 0 : 1
  vpc_id = aws_vpc.main[0].id

  tags = merge(local.common_tags, { Name = "${var.project}-${var.environment}-igw" })
}

resource "aws_eip" "nat" {
  count      = var.create_nat_gateway && !var.use_default_vpc ? 1 : 0
  domain     = "vpc"
  depends_on = [aws_internet_gateway.main]

  tags = merge(local.common_tags, { Name = "${var.project}-${var.environment}-nat-eip" })
}

resource "aws_nat_gateway" "main" {
  count         = var.create_nat_gateway && !var.use_default_vpc ? 1 : 0
  allocation_id = aws_eip.nat[0].id
  subnet_id     = aws_subnet.public[0].id

  tags = merge(local.common_tags, { Name = "${var.project}-${var.environment}-nat" })

  depends_on = [aws_internet_gateway.main]
}

resource "aws_subnet" "public" {
  count                   = var.use_default_vpc ? 0 : length(var.azs)
  vpc_id                  = aws_vpc.main[0].id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = var.azs[count.index]
  map_public_ip_on_launch = true

  tags = merge(local.common_tags, {
    Name = "${var.project}-${var.environment}-public-${var.azs[count.index]}"
    Tier = "public"
  })
}

resource "aws_subnet" "private" {
  count             = var.use_default_vpc ? 0 : length(var.azs)
  vpc_id            = aws_vpc.main[0].id
  cidr_block        = var.private_subnet_cidrs[count.index]
  availability_zone = var.azs[count.index]

  tags = merge(local.common_tags, {
    Name = "${var.project}-${var.environment}-private-${var.azs[count.index]}"
    Tier = "private"
  })
}

resource "aws_route_table" "public" {
  count  = var.use_default_vpc ? 0 : 1
  vpc_id = aws_vpc.main[0].id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main[0].id
  }

  tags = merge(local.common_tags, { Name = "${var.project}-${var.environment}-public-rt" })
}

resource "aws_route_table" "private" {
  count  = var.use_default_vpc ? 0 : 1
  vpc_id = aws_vpc.main[0].id

  dynamic "route" {
    for_each = var.create_nat_gateway ? [1] : []
    content {
      cidr_block     = "0.0.0.0/0"
      nat_gateway_id = aws_nat_gateway.main[0].id
    }
  }

  tags = merge(local.common_tags, { Name = "${var.project}-${var.environment}-private-rt" })
}

resource "aws_route_table_association" "public" {
  count          = var.use_default_vpc ? 0 : length(var.azs)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public[0].id
}

resource "aws_route_table_association" "private" {
  count          = var.use_default_vpc ? 0 : length(var.azs)
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private[0].id
}

resource "aws_security_group" "alb" {
  name        = "${var.project}-${var.environment}-alb-sg"
  description = "SG para ALB - permite 80/443 desde internet"
  vpc_id      = local.vpc_id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_tags, { Name = "${var.project}-${var.environment}-alb-sg" })
}

resource "aws_security_group" "ecs_tasks" {
  name        = "${var.project}-${var.environment}-ecs-tasks-sg"
  description = "SG para tasks ECS - permite todo el tráfico dentro de la VPC"
  vpc_id      = local.vpc_id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["10.0.0.0/8"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_tags, { Name = "${var.project}-${var.environment}-ecs-tasks-sg" })
}

output "vpc_id" {
  value = local.vpc_id
}

output "vpc_cidr" {
  value = var.use_default_vpc ? data.aws_vpc.default[0].cidr_block : var.vpc_cidr
}

output "public_subnet_ids" {
  value = var.use_default_vpc ? data.aws_subnets.default_public[0].ids : aws_subnet.public[*].id
}

output "private_subnet_ids" {
  value = var.use_default_vpc ? data.aws_subnets.default_private[0].ids : aws_subnet.private[*].id
}

output "alb_security_group_id" {
  value = aws_security_group.alb.id
}

output "ecs_tasks_security_group_id" {
  value = aws_security_group.ecs_tasks.id
}
