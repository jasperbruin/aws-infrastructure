terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Use S3 backend for state management
  backend "s3" {
    bucket         = "your-terraform-state-bucket"
    key            = "production/ecs-services/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "terraform-state-lock"
  }
}

provider "aws" {
  region = var.aws_region
}

# Store GitHub token in AWS Secrets Manager
resource "aws_secretsmanager_secret" "github_token" {
  name        = "github-container-registry-token"
  description = "GitHub Personal Access Token for GHCR access"
}

# You need to manually set the secret value:
# aws secretsmanager put-secret-value \
#   --secret-id github-container-registry-token \
#   --secret-string '{"username":"github-username","password":"ghp_YOUR_TOKEN"}'

module "my_app" {
  source = "../../modules/ecs-service"

  app_name    = "my-app"
  environment = "production"
  aws_region  = var.aws_region

  # Network configuration
  vpc_id             = var.vpc_id
  private_subnet_ids = var.private_subnet_ids
  public_subnet_ids  = var.public_subnet_ids

  # Application configuration
  ghcr_image     = "ghcr.io/your-org/your-app:latest"
  container_port = 8080
  cpu            = "512"
  memory         = "1024"
  desired_count  = 3

  # GitHub token for pulling from GHCR
  github_token_secret_arn = aws_secretsmanager_secret.github_token.arn
}

output "app_url" {
  description = "Application URL"
  value       = "http://${module.my_app.alb_dns_name}"
}

output "ecs_cluster_name" {
  value = module.my_app.cluster_name
}

output "ecs_service_name" {
  value = module.my_app.service_name
}