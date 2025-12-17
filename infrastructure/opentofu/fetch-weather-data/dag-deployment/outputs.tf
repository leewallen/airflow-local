output "deployment_status" {
  description = "Status of Airflow DAG deployment"
  value       = "Airflow DAG deployment configuration completed successfully!"
}

output "airflow_variable_set" {
  description = "Confirmation that OpenWeatherMap API key variable was set"
  value       = "Airflow Variable 'openweather_api_key' has been set"
}

output "openweather_connection_created" {
  description = "Confirmation that OpenWeatherMap HTTP connection was created"
  value       = "Airflow Connection 'openweather_api' has been created (HTTP to ${var.openweather_api_host}:${var.openweather_api_port})"
}

output "dag_location" {
  description = "Location of the DAG file"
  value       = "dags/fetch-weather-data/weather_dag.py"
}

output "dag_id" {
  description = "DAG ID in Airflow"
  value       = "fetch_weather_data"
}

output "dag_schedule" {
  description = "DAG execution schedule"
  value       = "Every 4 hours (0 */4 * * *)"
}

output "next_steps" {
  description = "Steps to verify and use the deployed DAG"
  value = <<-EOT
Next Steps:
1. Go to Airflow Web UI: http://localhost:8080
2. Navigate to the 'fetch_weather_data' DAG
3. Toggle the DAG ON (switch in left column)
4. Click 'Trigger DAG' to run manually or wait for scheduled execution
5. Monitor DAG runs in the Grid or Tree view
6. Check task logs for execution details

Verification Commands:
# Verify Airflow Variable was set
docker exec ${var.airflow_webserver_container} airflow variables get openweather_api_key

# Verify Connection was created
docker exec ${var.airflow_webserver_container} airflow connections get openweather_api

# List all DAGs
docker exec ${var.airflow_webserver_container} airflow dags list

# View DAG details
docker exec ${var.airflow_webserver_container} airflow dags list-runs -d fetch_weather_data
EOT
}

output "duckdb_verification" {
  description = "How to verify data in DuckDB"
  value = <<-EOT
Verify Data in DuckDB:
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck \
  -c "SELECT COUNT(*) as total_observations FROM weather_observations;"

View Recent Observations:
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck \
  -c "SELECT observation_time, city_name, weather_main, temp, humidity FROM weather_observations ORDER BY observation_time DESC LIMIT 10;"
EOT
}

output "configuration_file" {
  description = "Configuration summary file created"
  value       = "${path.module}/.dag-config.env"
}

output "airflow_container" {
  description = "Airflow webserver container being used"
  value       = var.airflow_webserver_container
}
