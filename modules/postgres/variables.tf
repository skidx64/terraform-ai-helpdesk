variable "project_name" {
  description = "Project name prefix"
  type        = string
}

variable "subnet_id" {
  description = "Subnet ID to place this instance in"
  type        = string
}

variable "security_group_id" {
  description = "Security group ID for this instance"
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

variable "db_password" {
  description = "Password for the PostgreSQL helpdesk user"
  type        = string
  sensitive   = true
}

variable "vpc_cidr" {
  description = "VPC CIDR passed to pg_hba.conf for remote access"
  type        = string
}
