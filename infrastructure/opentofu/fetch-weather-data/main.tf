terraform {
  required_version = ">= 1.6"
  required_providers {
    null = {
      source  = "hashicorp/null"
      version = "~> 3.2"
    }
  }
}

# Execute the DDL SQL file to create the weather_observations table
resource "null_resource" "create_weather_table" {
  provisioner "local-exec" {
    command = <<-EOT
      SQL_FILE="${path.module}/../../sql/fetch-weather-data/duckdb/ddl/create_weather_observations.sql"

      if [ ! -f "$SQL_FILE" ]; then
        echo "ERROR: SQL file not found at: $SQL_FILE"
        exit 1
      fi

      echo "Creating weather_observations table in DuckDB..."
      PGPASSWORD=${var.db_password} psql \
        -h ${var.db_host} \
        -p ${var.db_port} \
        -U ${var.db_user} \
        -d ${var.db_name} \
        -f "$SQL_FILE"

      if [ $? -eq 0 ]; then
        echo "Table creation successful!"
      else
        echo "ERROR: Table creation failed!"
        exit 1
      fi
    EOT
  }

  # Trigger a re-run if the SQL file changes
  triggers = {
    sql_file_hash = filemd5("${path.module}/../../sql/fetch-weather-data/duckdb/ddl/create_weather_observations.sql")
  }

  depends_on = []
}
