# ============================================================================
# Vault Module Variables
# ============================================================================

variable "vault_address" {
  description = "Vault server address"
  type        = string
  default     = "http://localhost:8200"
}

variable "vault_token" {
  description = "Vault authentication token"
  type        = string
  sensitive   = true
  default     = "dev-root-token"
}

variable "email_provider" {
  description = "Email provider: mailhog or gmail"
  type        = string
  default     = "mailhog"
}

variable "gmail_oauth2_client_id" {
  description = "Gmail OAuth2 client ID"
  type        = string
  default     = ""
  sensitive   = true
}

variable "gmail_oauth2_client_secret" {
  description = "Gmail OAuth2 client secret"
  type        = string
  default     = ""
  sensitive   = true
}

variable "gmail_oauth2_refresh_token" {
  description = "Gmail OAuth2 refresh token"
  type        = string
  default     = ""
  sensitive   = true
}

variable "gmail_smtp_user" {
  description = "Gmail SMTP user"
  type        = string
  default     = ""
}

variable "docker_compose_ready" {
  description = "Dependency on docker compose being ready"
  type        = string
}

variable "openweather_api_key" {
  description = "OpenWeather API key"
  type        = string
  default     = ""
  sensitive   = true
}

variable "duckdb_password" {
  description = "DuckDB password"
  type        = string
  default     = "duckdb"
  sensitive   = true
}

variable "slack_webhook_url" {
  description = "Slack webhook URL"
  type        = string
  default     = ""
  sensitive   = true
}
