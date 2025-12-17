# ============================================================================
# Vault Module Outputs
# ============================================================================

output "vault_ready" {
  description = "Indicates that Vault is ready"
  value       = null_resource.wait_for_vault.id
}

output "gmail_secret_path" {
  description = "Path to Gmail OAuth2 secret in Vault"
  value       = var.email_provider == "gmail" ? "secret/data/airflow/gmail-oauth2" : null
}
