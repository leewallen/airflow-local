output "table_creation_status" {
  description = "Status of the weather_observations table creation"
  value       = "weather_observations table created successfully in DuckDB (${var.db_name} database) on ${var.db_host}:${var.db_port}"
}

output "duckdb_connection_string" {
  description = "Connection string for accessing DuckDB from Airflow"
  value       = "postgresql://${var.db_user}@${var.db_host}:${var.db_port}/${var.db_name}"
  sensitive   = false
}

output "sql_file_location" {
  description = "Location of the DDL SQL file used to create the table"
  value       = "${path.module}/../../sql/fetch-weather-data/duckdb/ddl/create_weather_observations.sql"
}
