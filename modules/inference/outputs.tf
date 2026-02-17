output "private_ip" {
  description = "Private IP of the inference EC2 instance"
  value       = aws_instance.inference.private_ip
}

output "instance_id" {
  description = "Instance ID of the inference EC2"
  value       = aws_instance.inference.id
}
