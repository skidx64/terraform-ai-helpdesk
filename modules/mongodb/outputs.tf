output "private_ip" {
  description = "Private IP of the MongoDB EC2 instance"
  value       = aws_instance.mongodb.private_ip
}

output "instance_id" {
  description = "Instance ID of the MongoDB EC2"
  value       = aws_instance.mongodb.id
}
