# ============================================================================
# Main OpenTofu Configuration - Airflow Local Deployment
# ============================================================================

terraform {
  required_version = ">= 1.0"
}

# ============================================================================
# Local Variables
# ============================================================================

locals {
  docker_dir   = "${path.module}/../docker"
  project_root = "${path.module}/../.."

  # Dynamic SMTP configuration based on email_provider
  smtp_config = var.email_provider == "gmail" ? {
    host     = "smtp.gmail.com"
    port     = "587"
    starttls = "true"
    user     = var.gmail_smtp_user
    password = ""
  } : {
    host     = "mailhog"
    port     = "1025"
    starttls = "false"
    user     = ""
    password = ""
  }

  # Environment variables for .env file
  env_vars = {
    AIRFLOW_UID                    = var.airflow_uid
    _AIRFLOW_WWW_USER_USERNAME     = var.airflow_user
    _AIRFLOW_WWW_USER_PASSWORD     = var.airflow_password
    OPENWEATHER_API_KEY            = var.openweather_api_key
    POSTGRES_USER                  = var.postgres_user
    POSTGRES_PASSWORD              = var.postgres_password
    DUCKDB_PASSWORD                = var.duckdb_password
    SLACK_WEBHOOK_URL              = var.slack_webhook_url
    AIRFLOW__SMTP__SMTP_HOST       = local.smtp_config.host
    AIRFLOW__SMTP__SMTP_PORT       = local.smtp_config.port
    AIRFLOW__SMTP__SMTP_STARTTLS   = local.smtp_config.starttls
    AIRFLOW__SMTP__SMTP_USER       = local.smtp_config.user
    AIRFLOW__SMTP__SMTP_PASSWORD   = local.smtp_config.password
    VAULT_ADDR                     = "http://vault:8200"
    VAULT_TOKEN                    = "dev-root-token"
    AIRFLOW__CORE__LOAD_EXAMPLES   = "false"
  }
}

# ============================================================================
# Docker Module - Manages Docker Compose Infrastructure
# ============================================================================

module "docker" {
  source = "./modules/docker"

  docker_dir   = local.docker_dir
  project_root = local.project_root
  env_vars     = local.env_vars
}

# ============================================================================
# Vault Module - Manages Vault and Secrets
# ============================================================================

module "vault" {
  source = "./modules/vault"

  vault_address              = "http://localhost:8200"
  vault_token                = "dev-root-token"
  email_provider             = var.email_provider
  gmail_oauth2_client_id     = var.gmail_oauth2_client_id
  gmail_oauth2_client_secret = var.gmail_oauth2_client_secret
  gmail_oauth2_refresh_token = var.gmail_oauth2_refresh_token
  gmail_smtp_user            = var.gmail_smtp_user
  openweather_api_key        = var.openweather_api_key
  duckdb_password            = var.duckdb_password
  slack_webhook_url          = var.slack_webhook_url
  docker_compose_ready       = module.docker.services_ready
}

# ============================================================================
# Database Module - Manages Database Initialization
# ============================================================================

module "database" {
  source = "./modules/database"

  project_root   = local.project_root
  services_ready = module.docker.services_ready
}

# ============================================================================
# Airflow Module - Manages Airflow Configuration
# ============================================================================

module "airflow" {
  source = "./modules/airflow"

  database_initialized = module.database.database_initialized
  openweather_api_key  = var.openweather_api_key
  temperature_unit     = var.temperature_unit
  wind_speed_unit      = var.wind_speed_unit
  alert_recipients     = var.alert_recipients
  report_recipients    = var.report_recipients
  slack_webhook_url    = var.slack_webhook_url
  slack_bot_token      = var.slack_bot_token
  slack_channel_id     = var.slack_channel_id
  duckdb_password      = var.duckdb_password
  hue_bridge_ip        = var.hue_bridge_ip
  hue_api_key          = var.hue_api_key
  hue_bridge_port      = var.hue_bridge_port
  hue_group_id         = var.hue_group_id
  hue_light_ids        = var.hue_light_ids

  # Christmas lights group IDs
  christmas_lights_inside_group_id  = var.christmas_lights_inside_group_id
  christmas_lights_outside_group_id = var.christmas_lights_outside_group_id

  # DAG schedules
  fetch_weather_schedule                = var.fetch_weather_schedule
  christmas_lights_inside_on_schedule   = var.christmas_lights_inside_on_schedule
  christmas_lights_inside_off_schedule  = var.christmas_lights_inside_off_schedule
  christmas_lights_outside_on_schedule  = var.christmas_lights_outside_on_schedule
  christmas_lights_outside_off_schedule = var.christmas_lights_outside_off_schedule
  hue_state_schedule                    = var.hue_state_schedule
}
