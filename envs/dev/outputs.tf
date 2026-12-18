output "frontend_public_ip" {
  description = "Open this in the browser"
  value       = module.frontend.public_ip
}

output "backend_public_ip" {
  description = "Used by Jenkins for SSH"
  value       = module.backend.public_ip
}

output "backend_url" {
  description = "Used by the frontend (BACKEND_URL)"
  value       = "http://${module.backend.private_ip}:5000"
}

output "rds_endpoint" {
  description = "DB_HOST for the backend"
  value       = module.rds.address
}
