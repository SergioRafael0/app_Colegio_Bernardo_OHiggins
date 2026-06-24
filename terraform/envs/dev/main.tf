data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

locals {
  aws_account_id = data.aws_caller_identity.current.account_id
  region         = var.aws_region
  ecr_registry   = "${local.aws_account_id}.dkr.ecr.${local.region}.amazonaws.com"

  default_vpc = var.use_default_vpc ? (
    var.default_vpc_id != "" ? var.default_vpc_id : data.aws_vpc.default[0].id
  ) : ""
}

data "aws_vpc" "default" {
  count   = var.use_default_vpc && var.default_vpc_id == "" ? 1 : 0
  default = true
}

module "network" {
  source = "../../modules/network"

  project            = var.project
  environment        = var.environment
  use_default_vpc    = var.use_default_vpc
  default_vpc_id     = local.default_vpc
  create_nat_gateway = var.create_nat_gateway
  azs                = var.azs
  tags = {
    Owner = var.lab_owner
  }
}

module "ecr" {
  source = "../../modules/ecr"

  project     = var.project
  environment = var.environment
  tags = {
    Owner = var.lab_owner
  }
}

module "secrets" {
  source = "../../modules/secrets"

  count = var.db_user_secret_arn == "" || var.jwt_secret_arn == "" ? 1 : 0

  project        = var.project
  environment    = var.environment
  db_username    = var.rds_username
  db_password    = var.db_user_password
  jwt_secret_key = var.jwt_secret_key
  tags = {
    Owner = var.lab_owner
  }
}

locals {
  resolved_db_user_secret_arn = var.db_user_secret_arn != "" ? var.db_user_secret_arn : try(module.secrets[0].db_user_secret_arn, "")
  resolved_jwt_secret_arn     = var.jwt_secret_arn != "" ? var.jwt_secret_arn : try(module.secrets[0].jwt_secret_arn, "")
}

module "rds" {
  source = "../../modules/rds"

  project                     = var.project
  environment                 = var.environment
  vpc_id                      = module.network.vpc_id
  ecs_tasks_security_group_id = module.network.ecs_tasks_security_group_id
  private_subnet_ids          = module.network.private_subnet_ids
  existing_rds_endpoint       = var.rds_endpoint
  create_new_rds              = false
  db_username                 = var.rds_username
  db_password                 = var.db_user_password
  tags = {
    Owner = var.lab_owner
  }
}

module "alb" {
  source = "../../modules/alb"

  project               = var.project
  environment           = var.environment
  vpc_id                = module.network.vpc_id
  public_subnet_ids     = module.network.public_subnet_ids
  alb_security_group_id = module.network.alb_security_group_id
  enable_https          = var.enable_https
  certificate_arn       = var.certificate_arn
  tags = {
    Owner = var.lab_owner
  }
}

module "ecs" {
  source = "../../modules/ecs"

  project                       = var.project
  environment                   = var.environment
  aws_region                    = local.region
  vpc_id                        = module.network.vpc_id
  private_subnet_ids            = module.network.private_subnet_ids
  ecs_tasks_security_group_id   = module.network.ecs_tasks_security_group_id
  alb_security_group_id         = module.network.alb_security_group_id
  rds_endpoint                  = var.rds_endpoint
  rds_db_name_user              = var.rds_db_name_user
  rds_db_name_academy           = var.rds_db_name_academy
  rds_db_name_records           = var.rds_db_name_records
  rds_username                  = var.rds_username
  db_user_secret_arn            = local.resolved_db_user_secret_arn
  jwt_secret_arn                = local.resolved_jwt_secret_arn
  ecr_repository_urls           = module.ecr.repository_names
  ecr_registry                  = local.ecr_registry
  image_tag                     = var.image_tag
  use_execution_role_arn        = var.lab_role_arn
  use_task_role_arn             = var.lab_role_arn
  alb_target_group_frontend_arn = module.alb.frontend_target_group_arn
  alb_target_group_api_arn      = module.alb.api_target_group_arn
  tags = {
    Owner = var.lab_owner
  }

  depends_on = [
    module.ecr,
    module.alb,
    module.rds,
  ]
}
