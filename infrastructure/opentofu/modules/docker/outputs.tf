# ============================================================================
# Docker Module Outputs
# ============================================================================

output "env_file_path" {
  description = "Path to the generated .env file"
  value       = local_file.env_file.filename
}

output "services_ready" {
  description = "Indicates that all services are healthy and ready"
  value       = null_resource.wait_for_services.id
}
