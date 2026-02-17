variable "aws_region" {
  description = "AWS region to deploy resources"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name used as a prefix for all resources"
  type        = string
  default     = "helpdesk"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR block for the public subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "private_subnet_cidr" {
  description = "CIDR block for the private subnet"
  type        = string
  default     = "10.0.2.0/24"
}

variable "jwt_secret" {
  description = "JWT secret key for the FastAPI application"
  type        = string
  sensitive   = true
}

variable "db_password" {
  description = "Password for the PostgreSQL helpdesk user"
  type        = string
  sensitive   = true
  default     = "changeme123"
}

variable "app_repo_url" {
  description = "Git repository URL for the helpdesk app (leave empty to skip clone)"
  type        = string
  default     = ""
}
