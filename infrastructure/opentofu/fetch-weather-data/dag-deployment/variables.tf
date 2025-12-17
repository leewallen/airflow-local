variable "openweather_api_key" {
  description = "OpenWeatherMap API key"
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.openweather_api_key) > 0
    error_message = "OpenWeatherMap API key must not be empty."
  }
}

variable "airflow_webserver_container" {
  description = "Name of the Airflow webserver Docker container"
  type        = string
  default     = "airflow-webserver-1"

  validation {
    condition     = length(var.airflow_webserver_container) > 0
    error_message = "Airflow container name must not be empty."
  }
}

variable "openweather_api_host" {
  description = "OpenWeatherMap API host URL"
  type        = string
  default     = "https://api.openweathermap.org"

  validation {
    condition     = can(regex("^https://", var.openweather_api_host))
    error_message = "API host must be an HTTPS URL."
  }
}

variable "openweather_api_port" {
  description = "OpenWeatherMap API port (typically 443 for HTTPS)"
  type        = number
  default     = 443

  validation {
    condition     = var.openweather_api_port > 0 && var.openweather_api_port < 65536
    error_message = "Port must be between 1 and 65535."
  }
}

variable "trigger_test_run" {
  description = "Whether to trigger a test DAG run after configuration"
  type        = bool
  default     = false
}
