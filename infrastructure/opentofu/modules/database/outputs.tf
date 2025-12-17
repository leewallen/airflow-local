# ============================================================================
# Database Module Outputs
# ============================================================================

output "database_initialized" {
  description = "Indicates that database has been initialized"
  value       = null_resource.init_database.id
}
