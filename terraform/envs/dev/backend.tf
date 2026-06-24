terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.50"
    }
  }

  # Backend S3 con DynamoDB lock (recomendado para trabajo en equipo).
  # Si no tienes un bucket S3 configurado, comenta este bloque y Terraform
  # usará el state local (terraform.tfstate) en esta carpeta.
  #
  # Para configurar el backend:
  # 1. Crear bucket S3: aws s3 mb s3://colegio-tfstate-dev
  # 2. Habilitar versionado: aws s3api put-bucket-versioning --bucket colegio-tfstate-dev --versioning-configuration Status=Enabled
  # 3. Crear tabla DynamoDB para lock: aws dynamodb create-table --table-name colegio-tfstate-lock --attribute-definitions AttributeName=LockID,AttributeType=S --key-schema AttributeName=LockID,KeyType=HASH --provisioned-throughput ReadCapacityUnits=5,WriteCapacityUnits=5
  # 4. Descomentar el bloque backend "s3" de abajo
  #
  # backend "s3" {
  #   bucket         = "colegio-tfstate-dev"
  #   key            = "dev/terraform.tfstate"
  #   region         = "us-east-1"
  #   encrypt        = true
  #   dynamodb_table = "colegio-tfstate-lock"
  # }
}
