variable "aws_region" {
  type        = string
  description = "Región AWS"
  default     = "us-east-1"
}

variable "project" {
  type        = string
  default     = "colegio"
  description = "Nombre del proyecto"
}

variable "environment" {
  type        = string
  default     = "dev"
  description = "Entorno"
}

variable "lab_owner" {
  type        = string
  description = "Email del dueño del lab (para identificar recursos)"
  default     = "lab-user@colegio.local"
}

variable "use_default_vpc" {
  type        = bool
  description = "Usar VPC por defecto (recomendado para AWS Academy Learner Lab)"
  default     = true
}

variable "default_vpc_id" {
  type        = string
  description = "ID de la VPC por defecto. Dejar vacío para autodetectar."
  default     = ""
}

variable "create_nat_gateway" {
  type        = bool
  description = "Crear NAT Gateway. Recomendado false en labs."
  default     = false
}

variable "rds_endpoint" {
  type        = string
  description = "Endpoint del RDS existente (host:port). Requerido en labs."
  default     = "db-fullstack3.cchqspisn0hc.us-east-1.rds.amazonaws.com:5432"
}

variable "rds_db_name_user" {
  type    = string
  default = "user_db"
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
  type      = string
  default   = "postgres"
  sensitive = true
}

variable "db_user_secret_arn" {
  type        = string
  description = "ARN del secreto con password de BD (gestionado fuera de Terraform o por el módulo secrets)"
  default     = ""
}

variable "jwt_secret_arn" {
  type        = string
  description = "ARN del secreto con clave JWT"
  default     = ""
}

variable "lab_role_arn" {
  type        = string
  description = "ARN del LabRole (ej. arn:aws:iam::ACCOUNT:role/LabRole). Si se setea, se usa como task execution role y task role."
  default     = ""
}

variable "image_tag" {
  type        = string
  description = "Tag de las imágenes a desplegar"
  default     = "latest"
}

variable "enable_https" {
  type        = bool
  description = "Habilitar listener HTTPS (requiere certificate_arn)"
  default     = false
}

variable "certificate_arn" {
  type        = string
  description = "ARN del certificado ACM (si enable_https=true)"
  default     = ""
}

variable "azs" {
  type        = list(string)
  description = "AZs a usar (si se crea nueva VPC)"
  default     = ["us-east-1a", "us-east-1b"]
}

variable "db_user_password" {
  type        = string
  description = "Password de la BD (se usa para crear el secreto si db_user_secret_arn está vacío)"
  default     = "Fullstack123."
  sensitive   = true
}

variable "jwt_secret_key" {
  type        = string
  description = "Clave JWT (se usa para crear el secreto si jwt_secret_arn está vacío)"
  default     = "586B633834416E396D7436753879382F423F4428482B4C6250655367566B5970"
  sensitive   = true
}
