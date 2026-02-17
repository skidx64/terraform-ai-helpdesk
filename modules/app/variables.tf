variable "project_name" {
  description = "Project name prefix"
  type        = string
}

variable "subnet_id" {
  description = "Public subnet ID"
  type        = string
}

variable "security_group_id" {
  description = "Security group ID for the app EC2"
  type        = string
}

variable "key_pair_name" {
  description = "Name of the EC2 key pair"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "pg_host" {
  description = "Private IP of the PostgreSQL instance"
  type        = string
}

variable "mongo_url" {
  description = "MongoDB connection URL"
  type        = string
}

variable "ollama_url" {
  description = "Ollama API base URL"
  type        = string
}

variable "jwt_secret" {
  description = "JWT secret key"
  type        = string
  sensitive   = true
}

variable "db_password" {
  description = "PostgreSQL helpdesk user password"
  type        = string
  sensitive   = true
}

variable "app_repo_url" {
  description = "Git repository URL for the app (optional)"
  type        = string
  default     = ""
}
