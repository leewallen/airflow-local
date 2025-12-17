variable "airflow_webserver_container" {
  description = "Name of the Airflow webserver Docker container"
  type        = string
  default     = "airflow-webserver"
}

variable "hue_state_schedule" {
  description = "Cron schedule for the Hue state data collection DAG"
  type        = string
  default     = "*/15 * * * *"  # Every 15 minutes
}

variable "hue_bridge_ip" {
  description = "IP address of Philips Hue Bridge"
  type        = string
}

variable "hue_bridge_port" {
  description = "Port for Hue Bridge proxy"
  type        = string
  default     = "8889"
}

variable "hue_api_key" {
  description = "Philips Hue API key (username)"
  type        = string
  sensitive   = true
}

variable "trigger_test_run" {
  description = "Whether to trigger a test DAG run after deployment"
  type        = bool
  default     = false
}
