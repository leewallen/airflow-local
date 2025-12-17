# ============================================================================
# Airflow Module - Airflow Configuration (Variables & Connections)
# ============================================================================

terraform {
  required_version = ">= 1.0"
  required_providers {
    null = {
      source  = "hashicorp/null"
      version = "~> 3.2"
    }
  }
}

# ============================================================================
# Configure Airflow Variables
# ============================================================================

resource "null_resource" "configure_airflow" {
  provisioner "local-exec" {
    command = <<-EOT
      set -e
      echo "Configuring Airflow variables..."

      # Wait for Airflow webserver to be ready
      max_attempts=60
      attempt=0
      while [ $attempt -lt $max_attempts ]; do
        if docker exec airflow-webserver airflow version &>/dev/null; then
          echo "  Airflow webserver is ready"
          break
        fi
        echo "  Waiting for Airflow webserver... ($attempt/$max_attempts)"
        sleep 2
        attempt=$((attempt + 1))
      done

      # Set OpenWeatherMap API key
      echo "  Setting openweather_api_key..."
      docker exec airflow-webserver airflow variables set \
        openweather_api_key "${var.openweather_api_key}"

      # Set temperature unit preference
      echo "  Setting weather_temperature_unit..."
      docker exec airflow-webserver airflow variables set \
        weather_temperature_unit "${var.temperature_unit}"

      # Set wind speed unit preference
      echo "  Setting weather_wind_speed_unit..."
      docker exec airflow-webserver airflow variables set \
        weather_wind_speed_unit "${var.wind_speed_unit}"

      # Set Slack webhook URL if provided
      if [ -n "${var.slack_webhook_url}" ]; then
        echo "  Setting slack_webhook_url..."
        docker exec airflow-webserver airflow variables set \
          slack_webhook_url "${var.slack_webhook_url}"
      fi

      # Set alert recipients if provided
      alert_recipients='${jsonencode(var.alert_recipients)}'
      if [ -n "$alert_recipients" ] && [ "$alert_recipients" != "[]" ]; then
        echo "  Setting weather_alert_recipients..."
        docker exec airflow-webserver airflow variables set \
          weather_alert_recipients "$alert_recipients"
      fi

      # Set report recipients if provided
      report_recipients='${jsonencode(var.report_recipients)}'
      if [ -n "$report_recipients" ] && [ "$report_recipients" != "[]" ]; then
        echo "  Setting weather_report_recipients..."
        docker exec airflow-webserver airflow variables set \
          weather_report_recipients "$report_recipients"
      fi

      # Set Hue bridge configuration if provided
      if [ -n "${var.hue_bridge_ip}" ]; then
        echo "  Setting hue_bridge_ip..."
        docker exec airflow-webserver airflow variables set \
          hue_bridge_ip "${var.hue_bridge_ip}"
      fi

      if [ -n "${var.hue_api_key}" ]; then
        echo "  Setting hue_api_key..."
        docker exec airflow-webserver airflow variables set \
          hue_api_key "${var.hue_api_key}"
      fi

      if [ -n "${var.hue_bridge_port}" ]; then
        echo "  Setting hue_bridge_port..."
        docker exec airflow-webserver airflow variables set \
          hue_bridge_port "${var.hue_bridge_port}"
      fi

      if [ -n "${var.hue_group_id}" ]; then
        echo "  Setting hue_group_id..."
        docker exec airflow-webserver airflow variables set \
          hue_group_id "${var.hue_group_id}"
      fi

      if [ -n "${var.hue_light_ids}" ]; then
        echo "  Setting hue_light_ids..."
        docker exec airflow-webserver airflow variables set \
          hue_light_ids "${var.hue_light_ids}"
      fi

      if [ -n "${var.christmas_lights_inside_group_id}" ]; then
        echo "  Setting christmas_lights_inside_group_id..."
        docker exec airflow-webserver airflow variables set \
          christmas_lights_inside_group_id "${var.christmas_lights_inside_group_id}"
      fi

      if [ -n "${var.christmas_lights_outside_group_id}" ]; then
        echo "  Setting christmas_lights_outside_group_id..."
        docker exec airflow-webserver airflow variables set \
          christmas_lights_outside_group_id "${var.christmas_lights_outside_group_id}"
      fi

      # Set DAG schedule variables (if provided, otherwise DAGs use defaults)
      if [ -n "${var.fetch_weather_schedule}" ]; then
        echo "  Setting fetch_weather_schedule..."
        docker exec airflow-webserver airflow variables set \
          fetch_weather_schedule "${var.fetch_weather_schedule}"
      fi

      if [ -n "${var.christmas_lights_inside_on_schedule}" ]; then
        echo "  Setting christmas_lights_inside_on_schedule..."
        docker exec airflow-webserver airflow variables set \
          christmas_lights_inside_on_schedule "${var.christmas_lights_inside_on_schedule}"
      fi

      if [ -n "${var.christmas_lights_inside_off_schedule}" ]; then
        echo "  Setting christmas_lights_inside_off_schedule..."
        docker exec airflow-webserver airflow variables set \
          christmas_lights_inside_off_schedule "${var.christmas_lights_inside_off_schedule}"
      fi

      if [ -n "${var.christmas_lights_outside_on_schedule}" ]; then
        echo "  Setting christmas_lights_outside_on_schedule..."
        docker exec airflow-webserver airflow variables set \
          christmas_lights_outside_on_schedule "${var.christmas_lights_outside_on_schedule}"
      fi

      if [ -n "${var.christmas_lights_outside_off_schedule}" ]; then
        echo "  Setting christmas_lights_outside_off_schedule..."
        docker exec airflow-webserver airflow variables set \
          christmas_lights_outside_off_schedule "${var.christmas_lights_outside_off_schedule}"
      fi

      if [ -n "${var.hue_state_schedule}" ]; then
        echo "  Setting hue_state_schedule..."
        docker exec airflow-webserver airflow variables set \
          hue_state_schedule "${var.hue_state_schedule}"
      fi

      # Set Slack bot token and channel ID for file uploads (optional)
      if [ -n "${var.slack_bot_token}" ]; then
        echo "  Setting slack_bot_token..."
        docker exec airflow-webserver airflow variables set \
          slack_bot_token "${var.slack_bot_token}"
      fi

      if [ -n "${var.slack_channel_id}" ]; then
        echo "  Setting slack_channel_id..."
        docker exec airflow-webserver airflow variables set \
          slack_channel_id "${var.slack_channel_id}"
      fi

      # Create HTTP connection for OpenWeather API
      echo "  Creating openweather_api connection..."
      docker exec airflow-webserver airflow connections delete openweather_api 2>/dev/null || true
      docker exec airflow-webserver airflow connections add \
        openweather_api \
        --conn-type http \
        --conn-host https://api.openweathermap.org

      # Create DuckDB connection
      echo "  Creating duckdb_default..."
      docker exec airflow-webserver airflow connections delete duckdb_default 2>/dev/null || true
      docker exec airflow-webserver airflow connections add \
        duckdb_default \
        --conn-type postgres \
        --conn-host duckdb \
        --conn-port 5432 \
        --conn-login postgres \
        --conn-password "${var.duckdb_password}" \
        --conn-schema myduck

      echo "✓ Airflow configuration complete!"
    EOT
  }

  triggers = {
    database_ready = var.database_initialized
    api_key = var.openweather_api_key
    alert_recipients = jsonencode(var.alert_recipients)
    report_recipients = jsonencode(var.report_recipients)
    temperature_unit = var.temperature_unit
    wind_speed_unit = var.wind_speed_unit
    slack_webhook = var.slack_webhook_url
    slack_bot_token = var.slack_bot_token
    slack_channel_id = var.slack_channel_id
    duckdb_password = var.duckdb_password
    hue_bridge_ip = var.hue_bridge_ip
    hue_api_key = var.hue_api_key
    hue_bridge_port = var.hue_bridge_port
    hue_group_id = var.hue_group_id
    hue_light_ids = var.hue_light_ids
    christmas_lights_inside_group_id = var.christmas_lights_inside_group_id
    christmas_lights_outside_group_id = var.christmas_lights_outside_group_id
    fetch_weather_schedule = var.fetch_weather_schedule
    christmas_lights_inside_on_schedule = var.christmas_lights_inside_on_schedule
    christmas_lights_inside_off_schedule = var.christmas_lights_inside_off_schedule
    christmas_lights_outside_on_schedule = var.christmas_lights_outside_on_schedule
    christmas_lights_outside_off_schedule = var.christmas_lights_outside_off_schedule
    hue_state_schedule = var.hue_state_schedule
    version = "v12"
  }
}

# ============================================================================
# Configure SMTP Connection
# ============================================================================

resource "null_resource" "configure_smtp_connection" {
  depends_on = [null_resource.configure_airflow]

  provisioner "local-exec" {
    command = <<-EOT
      set -e
      echo "Configuring SMTP connection..."

      # Delete existing connection first to ensure clean state
      docker exec airflow-webserver airflow connections delete smtp_default 2>/dev/null || true

      # Create the connection
      docker exec airflow-webserver airflow connections add \
        smtp_default \
        --conn-type generic \
        --conn-host mailhog \
        --conn-port 1025

      echo "✓ SMTP connection configured!"
    EOT
  }

  triggers = {
    smtp_setup = "v2"
  }
}

# ============================================================================
# Configure Slack Connection
# ============================================================================

resource "null_resource" "configure_slack_connection" {
  depends_on = [null_resource.configure_airflow]

  provisioner "local-exec" {
    command = <<-EOT
      set -e

      # Only create Slack connection if webhook URL is provided
      if [ -n "${var.slack_webhook_url}" ]; then
        echo "Configuring Slack connection..."

        # Delete existing connection first to ensure clean state
        docker exec airflow-webserver airflow connections delete slack 2>/dev/null || true

        # Create the Slack connection
        docker exec airflow-webserver airflow connections add \
          slack \
          --conn-type slack \
          --conn-password "${var.slack_webhook_url}"

        echo "✓ Slack connection configured!"
      else
        echo "ⓘ Slack webhook URL not provided - skipping Slack connection setup"
      fi
    EOT
  }

  triggers = {
    slack_webhook = var.slack_webhook_url
    slack_setup = "v1"
  }
}
