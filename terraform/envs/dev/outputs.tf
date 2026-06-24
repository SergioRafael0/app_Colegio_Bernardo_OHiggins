output "vpc_id" {
  value = module.network.vpc_id
}

output "alb_dns_name" {
  value       = module.alb.alb_dns_name
  description = "DNS del ALB - acceso público al frontend"
}

output "alb_arn" {
  value = module.alb.alb_arn
}

output "ecs_cluster_name" {
  value = module.ecs.cluster_name
}

output "ecs_cluster_arn" {
  value = module.ecs.cluster_arn
}

output "ecr_repository_urls" {
  value       = module.ecr.repository_urls
  description = "URLs de los repos ECR por servicio"
}

output "service_names" {
  value       = module.ecs.service_names
  description = "Nombres de los ECS services"
}

output "cloudmap_namespace" {
  value       = module.ecs.cloudmap_namespace_name
  description = "Namespace de service discovery"
}

output "frontend_target_group_arn" {
  value = module.alb.frontend_target_group_arn
}

output "api_target_group_arn" {
  value = module.alb.api_target_group_arn
}

output "db_user_secret_arn" {
  value = local.resolved_db_user_secret_arn
}

output "jwt_secret_arn" {
  value = local.resolved_jwt_secret_arn
}

output "task_execution_role_arn" {
  value = module.ecs.task_execution_role_arn
}

output "task_role_arn" {
  value = module.ecs.task_role_arn
}
