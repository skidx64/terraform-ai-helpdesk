output "private_ip" {
  description = "Private IP of the PostgreSQL EC2 instance"
  value       = aws_instance.postgres.private_ip
}

output "instance_id" {
  description = "Instance ID of the PostgreSQL EC2"
  value       = aws_instance.postgres.id
}
