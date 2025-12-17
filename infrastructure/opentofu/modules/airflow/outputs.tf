# ============================================================================
# Airflow Module Outputs
# ============================================================================

output "airflow_configured" {
  description = "Indicates that Airflow has been configured"
  value       = null_resource.configure_airflow.id
}

output "smtp_configured" {
  description = "Indicates that SMTP connection has been configured"
  value       = null_resource.configure_smtp_connection.id
}

output "slack_configured" {
  description = "Indicates that Slack connection has been configured (if applicable)"
  value       = null_resource.configure_slack_connection.id
}
