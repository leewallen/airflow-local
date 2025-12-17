# ============================================================================
# OpenTofu Outputs - Service URLs and Connection Information
# ============================================================================

# ============================================================================
# Airflow UI
# ============================================================================

output "airflow_webui_url" {
  description = "Airflow web UI URL"
  value       = "http://localhost:8080"
}

output "airflow_webui_credentials" {
  description = "Airflow web UI login credentials"
  value = {
    username = "airflow"
    password = var.airflow_password
  }
  sensitive = true
}

# ============================================================================
# Service URLs
# ============================================================================

output "services_urls" {
  description = "URLs for all deployed services"
  value = {
    airflow_webui = "http://localhost:8080"
    mailhog_ui    = "http://localhost:8025"
    postgres      = "localhost:5432"
    duckdb        = "localhost:15432"
    redis         = "localhost:6379"
  }
}

# ============================================================================
# Database Connection Information
# ============================================================================

output "postgres_connection" {
  description = "PostgreSQL (Airflow metadata) connection details"
  value = {
    host     = "localhost"
    port     = 5432
    database = "airflow"
    user     = var.postgres_user
    password = var.postgres_password
    connection_string = "postgresql://${var.postgres_user}:${var.postgres_password}@localhost:5432/airflow"
  }
  sensitive = true
}

output "duckdb_connection" {
  description = "DuckDB (data warehouse) connection details"
  value = {
    host     = "localhost"
    port     = 15432
    database = "myduck"
    user     = "postgres"
    password = var.duckdb_password
    connection_string = "postgresql://postgres:${var.duckdb_password}@localhost:15432/myduck"
  }
  sensitive = true
}

output "redis_connection" {
  description = "Redis (message broker) connection details"
  value = {
    host = "localhost"
    port = 6379
  }
}

# ============================================================================
# Command Line Connection Examples
# ============================================================================

output "database_connection_commands" {
  description = "Commands to connect to databases"
  value = {
    postgres = "PGPASSWORD=${var.postgres_password} psql -h localhost -p 5432 -U ${var.postgres_user} -d airflow"
    duckdb   = "PGPASSWORD=${var.duckdb_password} psql -h localhost -p 15432 -U postgres -d myduck"
  }
  sensitive = true
}

# ============================================================================
# Airflow Configuration
# ============================================================================

output "airflow_config" {
  description = "Airflow configuration summary"
  value = {
    uid               = var.airflow_uid
    username          = var.airflow_user
    scheduler_interval = "${var.airflow_scheduler_interval}s"
    dag_discovery_interval = "${var.airflow_dag_discovery_interval}s"
  }
}

# ============================================================================
# Weather Service Configuration
# ============================================================================

output "weather_service_config" {
  description = "Weather service configuration"
  value = {
    location         = var.openweather_location.name
    latitude         = var.openweather_location.latitude
    longitude        = var.openweather_location.longitude
    temperature_unit = var.temperature_unit
    wind_speed_unit  = var.wind_speed_unit
    alert_recipients = length(var.alert_recipients) > 0 ? "Configured (${length(var.alert_recipients)} recipients)" : "Not configured"
    report_recipients = length(var.report_recipients) > 0 ? "Configured (${length(var.report_recipients)} recipients)" : "Not configured"
  }
}

# ============================================================================
# Email Alert Recipients
# ============================================================================

output "email_recipients_summary" {
  description = "Summary of configured email recipients"
  value = {
    alert_recipients = var.alert_recipients
    report_recipients = var.report_recipients
    alert_configured = length(var.alert_recipients) > 0 ? "Yes (${length(var.alert_recipients)} recipients)" : "No"
    report_configured = length(var.report_recipients) > 0 ? "Yes (${length(var.report_recipients)} recipients)" : "No"
  }
}

# ============================================================================
# Environment Information
# ============================================================================

output "environment_info" {
  description = "Environment and deployment information"
  value = {
    environment   = var.environment
    docker_dir    = "${path.module}/../docker"
    project_root  = "${path.module}/../.."
    env_file      = "${path.module}/../docker/.env"
  }
}

# ============================================================================
# Docker Compose Commands
# ============================================================================

output "docker_compose_commands" {
  description = "Useful Docker Compose commands"
  value = {
    view_logs = "docker compose -f infrastructure/docker/docker-compose.yml logs -f"
    restart_services = "docker compose -f infrastructure/docker/docker-compose.yml restart"
    stop_services = "docker compose -f infrastructure/docker/docker-compose.yml down"
    view_status = "docker compose -f infrastructure/docker/docker-compose.yml ps"
  }
}

# ============================================================================
# Next Steps
# ============================================================================

output "next_steps" {
  description = "Next steps after deployment"
  value = {
    step_1 = "Access Airflow at http://localhost:8080"
    step_2 = "Log in with: airflow / ${var.airflow_password}"
    step_3 = "Enable the fetch_weather_data DAG"
    step_4 = "Trigger the DAG to start weather data collection"
    step_5 = "Query DuckDB: PGPASSWORD=${var.duckdb_password} psql -h localhost -p 15432 -U postgres -d myduck"
  }
  sensitive = true
}

# ============================================================================
# Testing and Verification
# ============================================================================

output "verification_commands" {
  description = "Commands to verify deployment"
  value = {
    check_services = "docker compose -f infrastructure/docker/docker-compose.yml ps"
    check_airflow_health = "curl -s http://localhost:8080/api/v1/health | jq ."
    check_duckdb = "PGPASSWORD=${var.duckdb_password} psql -h localhost -p 15432 -U postgres -d myduck -c 'SELECT COUNT(*) FROM weather_observations;'"
    check_airflow_vars = "docker exec airflow-webserver-1 airflow variables list | grep weather_"
    check_mail = "curl -s http://localhost:8025/api/v2/messages | jq . | head -20"
  }
  sensitive = true
}

# ============================================================================
# Sensitive Information Summary
# ============================================================================

output "credentials_summary" {
  description = "Summary of credentials (passwords hidden)"
  value = {
    airflow_user = var.airflow_user
    airflow_password_set = var.airflow_password != "" ? "✓ Set" : "✗ Not set"
    postgres_password_set = var.postgres_password != "" ? "✓ Set" : "✗ Not set"
    duckdb_password_set = var.duckdb_password != "" ? "✓ Set" : "✗ Not set"
    openweather_api_key_set = var.openweather_api_key != "" ? "✓ Set" : "✗ Not set"
  }
  sensitive = true
}
