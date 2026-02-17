output "public_ip" {
  description = "Public IP of the app EC2 instance"
  value       = aws_instance.app.public_ip
}

output "public_dns" {
  description = "Public DNS of the app EC2 instance"
  value       = aws_instance.app.public_dns
}

output "instance_id" {
  description = "Instance ID of the app EC2"
  value       = aws_instance.app.id
}
