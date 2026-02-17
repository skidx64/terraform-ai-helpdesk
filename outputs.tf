output "app_public_ip" {
  description = "Public IP of the app EC2 instance"
  value       = module.app.public_ip
}

output "app_public_dns" {
  description = "Public DNS of the app EC2 instance"
  value       = module.app.public_dns
}

output "ssh_app" {
  description = "SSH command to connect to the app server"
  value       = "ssh -i helpdesk.pem ubuntu@${module.app.public_ip}"
}

output "private_key_path" {
  description = "Path to the generated SSH private key"
  value       = local_file.pem.filename
}

output "api_url" {
  description = "URL to reach the FastAPI application"
  value       = "http://${module.app.public_ip}/docs"
}
