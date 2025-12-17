# ============================================================================
# Vault Module - Secret Management
# ============================================================================

terraform {
  required_version = ">= 1.0"
  required_providers {
    null = {
      source  = "hashicorp/null"
      version = "~> 3.2"
    }
    vault = {
      source  = "hashicorp/vault"
      version = "~> 3.23"
    }
  }
}

provider "vault" {
  address = var.vault_address
  token   = var.vault_token
}

# ============================================================================
# Wait for Vault to Be Ready
# ============================================================================

resource "null_resource" "wait_for_vault" {
  provisioner "local-exec" {
    command = <<-EOT
      echo "Waiting for Vault to be ready..."
      max_attempts=30
      attempt=0
      while [ $attempt -lt $max_attempts ]; do
        if curl -sf ${var.vault_address}/v1/sys/health > /dev/null 2>&1; then
          echo "Vault is ready"
          break
        fi
        echo "Waiting for Vault... ($attempt/$max_attempts)"
        sleep 2
        attempt=$((attempt + 1))
      done
    EOT
  }

  triggers = {
    docker_ready = var.docker_compose_ready
  }
}

# ============================================================================
# Store Gmail Credentials in Vault
# ============================================================================

resource "vault_kv_secret_v2" "gmail_oauth2" {
  count = var.email_provider == "gmail" ? 1 : 0

  mount = "secret"
  name  = "airflow/gmail-oauth2"

  data_json = jsonencode({
    client_id     = var.gmail_oauth2_client_id
    client_secret = var.gmail_oauth2_client_secret
    refresh_token = var.gmail_oauth2_refresh_token
    smtp_user     = var.gmail_smtp_user
  })

  depends_on = [null_resource.wait_for_vault]
}

# ============================================================================
# Store OpenWeather API Key in Vault
# ============================================================================

resource "vault_kv_secret_v2" "openweather_api_key" {
  count = var.openweather_api_key != "" ? 1 : 0

  mount = "secret"
  name  = "variables/openweather_api_key"

  data_json = jsonencode({
    value = var.openweather_api_key
  })

  depends_on = [null_resource.wait_for_vault]
}

# ============================================================================
# Store Standard Airflow Connections in Vault
# ============================================================================

# SMTP Connection (MailHog)
resource "vault_kv_secret_v2" "smtp_connection" {
  mount = "secret"
  name  = "connections/smtp_default"

  data_json = jsonencode({
    conn_type = "smtp"
    host      = "mailhog"
    port      = 1025
    login     = ""
    password  = ""
  })

  depends_on = [null_resource.wait_for_vault]
}

# DuckDB Connection (via PostgreSQL protocol)
resource "vault_kv_secret_v2" "duckdb_connection" {
  mount = "secret"
  name  = "connections/duckdb_default"

  data_json = jsonencode({
    conn_type = "postgres"
    host      = "duckdb"
    port      = 5432
    login     = "postgres"
    password  = var.duckdb_password
    schema    = "myduck"
  })

  depends_on = [null_resource.wait_for_vault]
}

# OpenWeather API HTTP Connection
resource "vault_kv_secret_v2" "openweather_api_connection" {
  count = var.openweather_api_key != "" ? 1 : 0

  mount = "secret"
  name  = "connections/openweather_api"

  data_json = jsonencode({
    conn_type = "http"
    host      = "https://api.openweathermap.org"
    extra     = jsonencode({ api_key = var.openweather_api_key })
  })

  depends_on = [null_resource.wait_for_vault]
}

# Slack Webhook URL Variable (if provided)
resource "vault_kv_secret_v2" "slack_webhook_url" {
  count = var.slack_webhook_url != "" ? 1 : 0

  mount = "secret"
  name  = "variables/slack_webhook_url"

  data_json = jsonencode({
    value = var.slack_webhook_url
  })

  depends_on = [null_resource.wait_for_vault]
}

# Slack Connection (if webhook URL provided)
resource "vault_kv_secret_v2" "slack_connection" {
  count = var.slack_webhook_url != "" ? 1 : 0

  mount = "secret"
  name  = "connections/slack"

  data_json = jsonencode({
    conn_type = "slack"
    password  = var.slack_webhook_url
  })

  depends_on = [null_resource.wait_for_vault]
}
