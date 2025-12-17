# ============================================================================
# OpenTofu Variables for Docker Compose & Airflow Configuration
# ============================================================================

# ============================================================================
# User and Authentication
# ============================================================================

variable "airflow_uid" {
  description = "Airflow UID (use your system user ID: `id -u`)"
  type        = number
  default     = 50000
}

variable "airflow_user" {
  description = "Airflow web UI username"
  type        = string
  default     = "airflow"
}

variable "airflow_password" {
  description = "Airflow web UI password"
  type        = string
  sensitive   = true
  validation {
    condition     = length(var.airflow_password) >= 8
    error_message = "Airflow password must be at least 8 characters."
  }
}

# ============================================================================
# Database Credentials
# ============================================================================

variable "postgres_user" {
  description = "PostgreSQL (Airflow metadata) username"
  type        = string
  default     = "airflow"
}

variable "postgres_password" {
  description = "PostgreSQL (Airflow metadata) password"
  type        = string
  sensitive   = true
  default     = "airflow"
}

variable "duckdb_password" {
  description = "DuckDB (data warehouse) password"
  type        = string
  sensitive   = true
  default     = "duckdb"
}

# ============================================================================
# OpenWeatherMap Configuration
# ============================================================================

variable "openweather_api_key" {
  description = "OpenWeatherMap API key (get from https://openweathermap.org/api)"
  type        = string
  sensitive   = true
}

variable "openweather_location" {
  description = "Location for weather data (latitude, longitude)"
  type = object({
    latitude  = number
    longitude = number
    name      = string
  })
  default = {
    latitude  = 47.7972
    longitude = -122.2029
    name      = "Seattle, WA"
  }
}

# ============================================================================
# Email Alert Configuration
# ============================================================================

variable "alert_recipients" {
  description = "Email addresses for weather alerts"
  type        = list(string)
  default     = []

  validation {
    condition = alltrue([
      for email in var.alert_recipients :
      can(regex("^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$", email))
    ])
    error_message = "All alert recipients must be valid email addresses"
  }
}

variable "report_recipients" {
  description = "Email addresses for weather reports"
  type        = list(string)
  default     = []

  validation {
    condition = alltrue([
      for email in var.report_recipients :
      can(regex("^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$", email))
    ])
    error_message = "All report recipients must be valid email addresses"
  }
}

variable "temperature_unit" {
  description = "Temperature display unit"
  type        = string
  default     = "fahrenheit"

  validation {
    condition     = contains(["fahrenheit", "celsius"], var.temperature_unit)
    error_message = "Temperature unit must be either 'fahrenheit' or 'celsius'"
  }
}

variable "wind_speed_unit" {
  description = "Wind speed display unit"
  type        = string
  default     = "mph"

  validation {
    condition     = contains(["mph", "kph"], var.wind_speed_unit)
    error_message = "Wind speed unit must be either 'mph' or 'kph'"
  }
}

# ============================================================================
# Slack Notification Configuration
# ============================================================================

variable "slack_webhook_url" {
  description = "Slack incoming webhook URL for alerts and reports"
  type        = string
  default     = ""
  sensitive   = true
}

variable "slack_bot_token" {
  description = "Slack bot token for file uploads (starts with xoxb-)"
  type        = string
  default     = ""
  sensitive   = true
}

variable "slack_channel_id" {
  description = "Slack channel ID for file uploads (e.g., C1234567890)"
  type        = string
  default     = ""
}

# ============================================================================
# Philips Hue Configuration
# ============================================================================

variable "hue_bridge_ip" {
  description = "IP address of Philips Hue Bridge"
  type        = string
  default     = ""
}

variable "hue_api_key" {
  description = "Philips Hue API key/username"
  type        = string
  default     = ""
  sensitive   = true
}

variable "hue_bridge_port" {
  description = "Philips Hue Bridge port (typically 8889 for proxy on Mac)"
  type        = number
  default     = 8889
}

variable "hue_group_id" {
  description = "Philips Hue group ID for lights (preferred over individual lights) - DEPRECATED: Use christmas_lights_inside_group_id or christmas_lights_outside_group_id"
  type        = string
  default     = ""
}

variable "hue_light_ids" {
  description = "Comma-separated individual light IDs (used if hue_group_id is empty)"
  type        = string
  default     = ""
}

variable "christmas_lights_inside_group_id" {
  description = "Philips Hue group ID for inside Christmas lights"
  type        = string
  default     = "91"
}

variable "christmas_lights_outside_group_id" {
  description = "Philips Hue group ID for outside Christmas lights"
  type        = string
  default     = ""
}

# ============================================================================
# DAG Schedule Configuration
# ============================================================================

variable "fetch_weather_schedule" {
  description = "Cron expression for fetch_weather_data DAG schedule"
  type        = string
  default     = "*/30 * * * *"  # Every 30 minutes
}

variable "christmas_lights_inside_on_schedule" {
  description = "Cron expression for christmas_lights_inside_turn_on DAG schedule"
  type        = string
  default     = "0 16 * * *"  # 4:00 PM Pacific daily
}

variable "christmas_lights_inside_off_schedule" {
  description = "Cron expression for christmas_lights_inside_turn_off DAG schedule"
  type        = string
  default     = "0 23 * * *"  # 11:00 PM Pacific daily
}

variable "christmas_lights_outside_on_schedule" {
  description = "Cron expression for christmas_lights_outside_turn_on DAG schedule"
  type        = string
  default     = "0 16 * * *"  # 4:00 PM Pacific daily
}

variable "christmas_lights_outside_off_schedule" {
  description = "Cron expression for christmas_lights_outside_turn_off DAG schedule"
  type        = string
  default     = "0 23 * * *"  # 11:00 PM Pacific daily
}

variable "hue_state_schedule" {
  description = "Cron expression for fetch_hue_state_data DAG schedule"
  type        = string
  default     = "*/15 * * * *"  # Every 15 minutes
}

# ============================================================================
# Email Provider Configuration
# ============================================================================

variable "email_provider" {
  description = "Email provider: mailhog (local testing) or gmail (production)"
  type        = string
  default     = "mailhog"

  validation {
    condition     = contains(["mailhog", "gmail"], var.email_provider)
    error_message = "Email provider must be 'mailhog' or 'gmail'"
  }
}

variable "gmail_oauth2_client_id" {
  description = "Gmail OAuth2 client ID from Google Cloud Console"
  type        = string
  default     = ""
  sensitive   = true
}

variable "gmail_oauth2_client_secret" {
  description = "Gmail OAuth2 client secret from Google Cloud Console"
  type        = string
  default     = ""
  sensitive   = true
}

variable "gmail_oauth2_refresh_token" {
  description = "Gmail OAuth2 refresh token (obtained via oauth2 flow)"
  type        = string
  default     = ""
  sensitive   = true
}

variable "gmail_smtp_user" {
  description = "Gmail email address for SMTP (sender)"
  type        = string
  default     = ""
}

# ============================================================================
# Environment and Deployment Settings
# ============================================================================

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of: dev, staging, prod"
  }
}

variable "docker_registry" {
  description = "Docker registry for pulling images"
  type        = string
  default     = "docker.io"
}

variable "enable_airflow_logging" {
  description = "Enable verbose Airflow logging"
  type        = bool
  default     = false
}

# ============================================================================
# Advanced Configuration
# ============================================================================

variable "airflow_scheduler_interval" {
  description = "Airflow scheduler check interval (seconds)"
  type        = number
  default     = 5
}

variable "airflow_dag_discovery_interval" {
  description = "DAG discovery interval (seconds)"
  type        = number
  default     = 60
}

variable "redis_max_memory" {
  description = "Redis max memory (e.g., 256mb, 1gb)"
  type        = string
  default     = "256mb"
}
