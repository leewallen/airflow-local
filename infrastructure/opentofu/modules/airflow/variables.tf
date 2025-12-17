# ============================================================================
# Airflow Module Variables
# ============================================================================

variable "database_initialized" {
  description = "Dependency on database being initialized"
  type        = string
}

variable "openweather_api_key" {
  description = "OpenWeatherMap API key"
  type        = string
  sensitive   = true
}

variable "temperature_unit" {
  description = "Temperature display unit (fahrenheit or celsius)"
  type        = string
  default     = "fahrenheit"
}

variable "wind_speed_unit" {
  description = "Wind speed display unit (mph or kph)"
  type        = string
  default     = "mph"
}

variable "alert_recipients" {
  description = "Email addresses for weather alerts"
  type        = list(string)
  default     = []
}

variable "report_recipients" {
  description = "Email addresses for weather reports"
  type        = list(string)
  default     = []
}

variable "slack_webhook_url" {
  description = "Slack webhook URL for notifications"
  type        = string
  default     = ""
  sensitive   = true
}

variable "slack_bot_token" {
  description = "Slack bot token for file uploads"
  type        = string
  default     = ""
  sensitive   = true
}

variable "slack_channel_id" {
  description = "Slack channel ID for file uploads"
  type        = string
  default     = ""
}

variable "duckdb_password" {
  description = "DuckDB password"
  type        = string
  sensitive   = true
}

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
  description = "Philips Hue Bridge port"
  type        = number
  default     = 8889
}

variable "hue_group_id" {
  description = "Philips Hue group ID for lights"
  type        = string
  default     = ""
}

variable "hue_light_ids" {
  description = "Comma-separated individual light IDs"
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

variable "fetch_weather_schedule" {
  description = "Cron expression for fetch_weather_data DAG schedule"
  type        = string
  default     = "*/30 * * * *"
}

variable "christmas_lights_inside_on_schedule" {
  description = "Cron expression for christmas_lights_inside_turn_on DAG schedule"
  type        = string
  default     = "0 16 * * *"
}

variable "christmas_lights_inside_off_schedule" {
  description = "Cron expression for christmas_lights_inside_turn_off DAG schedule"
  type        = string
  default     = "0 23 * * *"
}

variable "christmas_lights_outside_on_schedule" {
  description = "Cron expression for christmas_lights_outside_turn_on DAG schedule"
  type        = string
  default     = "0 16 * * *"
}

variable "christmas_lights_outside_off_schedule" {
  description = "Cron expression for christmas_lights_outside_turn_off DAG schedule"
  type        = string
  default     = "0 23 * * *"
}

variable "hue_state_schedule" {
  description = "Cron expression for fetch_hue_state_data DAG schedule"
  type        = string
  default     = "*/15 * * * *"
}
