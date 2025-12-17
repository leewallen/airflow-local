#!/bin/bash
#
# Slack configuration setup script
# Sets up Slack webhook URL as an Airflow Variable
#

set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
PROJECT_ROOT="$( cd "$SCRIPT_DIR/.." && pwd )"
ENV_FILE="$PROJECT_ROOT/infrastructure/docker/.env"

echo "==========================================="
echo "Slack Webhook Configuration Setup"
echo "==========================================="
echo ""

# Check if .env file exists
if [ ! -f "$ENV_FILE" ]; then
    echo "❌ .env file not found at $ENV_FILE"
    echo "Please ensure infrastructure/docker/.env exists"
    exit 1
fi

# Extract SLACK_WEBHOOK_URL from .env
SLACK_WEBHOOK_URL=$(grep -E '^SLACK_WEBHOOK_URL=' "$ENV_FILE" | cut -d '=' -f2-)

if [ -z "$SLACK_WEBHOOK_URL" ]; then
    echo "❌ SLACK_WEBHOOK_URL not found in .env file"
    echo "Please add your Slack webhook URL to infrastructure/docker/.env:"
    echo "  SLACK_WEBHOOK_URL=https://hooks.slack.com/services/..."
    exit 1
fi

# Check if webhook URL is just a placeholder
if [ "$SLACK_WEBHOOK_URL" = "" ] || [ "$SLACK_WEBHOOK_URL" = "https://hooks.slack.com/services/..." ]; then
    echo "❌ SLACK_WEBHOOK_URL is not configured"
    echo "Please add your actual Slack webhook URL to infrastructure/docker/.env"
    exit 1
fi

echo "Found Slack webhook URL in .env file"
echo ""

# Check if Airflow scheduler is running
echo "Checking if Airflow scheduler is running..."
if ! docker-compose -f "$PROJECT_ROOT/infrastructure/docker/docker-compose.yml" ps | grep -q "airflow-scheduler.*Up"; then
    echo "⚠️  Airflow scheduler is not running"
    echo "Starting Airflow services..."
    docker-compose -f "$PROJECT_ROOT/infrastructure/docker/docker-compose.yml" up -d
    echo "Waiting for Airflow to be ready..."
    sleep 10
fi

# Wait for scheduler to be ready
echo ""
echo "Waiting for Airflow scheduler to be ready..."
for i in {1..30}; do
    if docker-compose -f "$PROJECT_ROOT/infrastructure/docker/docker-compose.yml" exec -T airflow-scheduler airflow version > /dev/null 2>&1; then
        echo "✓ Airflow scheduler is ready"
        break
    fi
    if [ $i -eq 30 ]; then
        echo "⚠️  Airflow scheduler is taking longer to start"
        echo "You can manually set the variable with:"
        echo "  docker-compose -f infrastructure/docker/docker-compose.yml exec airflow-scheduler airflow variables set slack_webhook_url \"$SLACK_WEBHOOK_URL\""
        exit 0
    fi
    echo "  Waiting... ($i/30)"
    sleep 1
done

# Set the Airflow variable
echo ""
echo "Setting Slack webhook URL as Airflow Variable..."
docker-compose -f "$PROJECT_ROOT/infrastructure/docker/docker-compose.yml" exec -T airflow-scheduler airflow variables set slack_webhook_url "$SLACK_WEBHOOK_URL"

if [ $? -eq 0 ]; then
    echo "✓ Successfully set slack_webhook_url variable"
else
    echo "❌ Failed to set Airflow variable"
    exit 1
fi

# Verify the variable was set
echo ""
echo "Verifying variable was set..."
VERIFY=$(docker-compose -f "$PROJECT_ROOT/infrastructure/docker/docker-compose.yml" exec -T airflow-scheduler airflow variables get slack_webhook_url 2>/dev/null || echo "")

if [ ! -z "$VERIFY" ]; then
    echo "✓ Variable verified successfully"
else
    echo "⚠️  Could not verify variable (this may be normal)"
fi

echo ""
echo "==========================================="
echo "✓ Slack webhook configuration completed!"
echo "==========================================="
echo ""
echo "Your Slack webhook is now configured as:"
echo "  - Environment Variable: SLACK_WEBHOOK_URL (in .env)"
echo "  - Airflow Variable: slack_webhook_url"
echo ""
echo "Next steps:"
echo "1. Trigger the weather DAG to test:"
echo "   docker-compose -f infrastructure/docker/docker-compose.yml exec airflow-scheduler airflow dags trigger fetch_weather_data"
echo ""
echo "2. Monitor the DAG run:"
echo "   - Open http://localhost:8080 in your browser"
echo "   - Watch the DAG execution"
echo ""
echo "3. Check your Slack channel for messages:"
echo "   - Alerts appear when extreme weather is detected"
echo "   - Reports appear as part of the regular schedule"
echo ""
