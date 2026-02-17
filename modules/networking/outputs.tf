output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "public_subnet_id" {
  description = "ID of the public subnet"
  value       = aws_subnet.public.id
}

output "private_subnet_id" {
  description = "ID of the private subnet"
  value       = aws_subnet.private.id
}

output "sg_app_id" {
  description = "Security group ID for the app EC2"
  value       = aws_security_group.app.id
}

output "sg_inference_id" {
  description = "Security group ID for the inference EC2"
  value       = aws_security_group.inference.id
}

output "sg_postgres_id" {
  description = "Security group ID for the PostgreSQL EC2"
  value       = aws_security_group.postgres.id
}

output "sg_mongodb_id" {
  description = "Security group ID for the MongoDB EC2"
  value       = aws_security_group.mongodb.id
}
