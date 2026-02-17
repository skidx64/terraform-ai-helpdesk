terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.4"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# ─── SSH Key Pair ────────────────────────────────────────────────────────────

resource "tls_private_key" "main" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "main" {
  key_name   = "${var.project_name}-key"
  public_key = tls_private_key.main.public_key_openssh

  tags = {
    Name    = "${var.project_name}-key"
    Project = var.project_name
  }
}

resource "local_file" "pem" {
  content         = tls_private_key.main.private_key_pem
  filename        = "${path.module}/helpdesk.pem"
  file_permission = "0600"
}

# ─── Networking ──────────────────────────────────────────────────────────────

module "networking" {
  source = "./modules/networking"

  project_name        = var.project_name
  vpc_cidr            = var.vpc_cidr
  public_subnet_cidr  = var.public_subnet_cidr
  private_subnet_cidr = var.private_subnet_cidr
  aws_region          = var.aws_region
}

# ─── Backend: PostgreSQL ─────────────────────────────────────────────────────

module "postgres" {
  source = "./modules/postgres"

  project_name      = var.project_name
  subnet_id         = module.networking.private_subnet_id
  security_group_id = module.networking.sg_postgres_id
  key_pair_name     = aws_key_pair.main.key_name
  db_password       = var.db_password
  vpc_cidr          = var.vpc_cidr
}

# ─── Backend: MongoDB ────────────────────────────────────────────────────────

module "mongodb" {
  source = "./modules/mongodb"

  project_name      = var.project_name
  subnet_id         = module.networking.private_subnet_id
  security_group_id = module.networking.sg_mongodb_id
  key_pair_name     = aws_key_pair.main.key_name
}

# ─── Backend: Inference (Ollama + Mistral) ───────────────────────────────────

module "inference" {
  source = "./modules/inference"

  project_name      = var.project_name
  subnet_id         = module.networking.private_subnet_id
  security_group_id = module.networking.sg_inference_id
  key_pair_name     = aws_key_pair.main.key_name
}

# ─── Frontend: App EC2 ───────────────────────────────────────────────────────

module "app" {
  source = "./modules/app"

  project_name      = var.project_name
  subnet_id         = module.networking.public_subnet_id
  security_group_id = module.networking.sg_app_id
  key_pair_name     = aws_key_pair.main.key_name

  pg_host      = module.postgres.private_ip
  mongo_url    = "mongodb://${module.mongodb.private_ip}:27017"
  ollama_url   = "http://${module.inference.private_ip}:11434"
  jwt_secret   = var.jwt_secret
  db_password  = var.db_password
  app_repo_url = var.app_repo_url
}
