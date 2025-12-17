#!/usr/bin/env bash
set -e

# ============================================================================
# Airflow Complete Restart Script
# ============================================================================
# This script restarts the entire Airflow system and loads secrets into Vault
# ============================================================================

echo "=========================================="
echo "Airflow Complete Restart Script"
echo "=========================================="
echo ""

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Get script directory (calculate before any cd commands)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Find project root (directory containing .git)
PROJECT_ROOT="$SCRIPT_DIR"
while [ ! -d "$PROJECT_ROOT/.git" ] && [ "$PROJECT_ROOT" != "/" ]; do
    PROJECT_ROOT="$(cd "$PROJECT_ROOT/.." && pwd)"
done

if [ ! -d "$PROJECT_ROOT/.git" ]; then
    echo -e "${RED}❌ Error: Could not find project root (no .git directory found)${NC}"
    exit 1
fi

# Extract settings from terraform.tfvars
echo "Reading configuration from terraform.tfvars..."
API_KEY=$(grep "^openweather_api_key" "$PROJECT_ROOT/infrastructure/opentofu/terraform.tfvars" | cut -d'"' -f2)
SLACK_WEBHOOK=$(grep "^slack_webhook_url" "$PROJECT_ROOT/infrastructure/opentofu/terraform.tfvars" | cut -d'"' -f2)
SLACK_BOT_TOKEN=$(grep "^slack_bot_token" "$PROJECT_ROOT/infrastructure/opentofu/terraform.tfvars" | cut -d'"' -f2)
SLACK_CHANNEL_ID=$(grep "^slack_channel_id" "$PROJECT_ROOT/infrastructure/opentofu/terraform.tfvars" | cut -d'"' -f2)
HUE_BRIDGE_IP=$(grep "^hue_bridge_ip" "$PROJECT_ROOT/infrastructure/opentofu/terraform.tfvars" | cut -d'"' -f2)
HUE_API_KEY=$(grep "^hue_api_key" "$PROJECT_ROOT/infrastructure/opentofu/terraform.tfvars" | cut -d'"' -f2)
HUE_BRIDGE_PORT=$(grep "^hue_bridge_port" "$PROJECT_ROOT/infrastructure/opentofu/terraform.tfvars" | cut -d'=' -f2 | tr -d ' ')
HUE_GROUP_ID=$(grep "^hue_group_id" "$PROJECT_ROOT/infrastructure/opentofu/terraform.tfvars" | cut -d'"' -f2)
HUE_LIGHT_IDS=$(grep "^hue_light_ids" "$PROJECT_ROOT/infrastructure/opentofu/terraform.tfvars" | cut -d'"' -f2)
CHRISTMAS_LIGHTS_INSIDE_GROUP_ID=$(grep "^christmas_lights_inside_group_id" "$PROJECT_ROOT/infrastructure/opentofu/terraform.tfvars" | cut -d'"' -f2)
CHRISTMAS_LIGHTS_OUTSIDE_GROUP_ID=$(grep "^christmas_lights_outside_group_id" "$PROJECT_ROOT/infrastructure/opentofu/terraform.tfvars" | cut -d'"' -f2)
DUCKDB_PASSWORD=$(grep "^duckdb_password" "$PROJECT_ROOT/infrastructure/opentofu/terraform.tfvars" | cut -d'"' -f2)

if [ -z "$API_KEY" ]; then
    echo -e "${RED}❌ Error: Could not find openweather_api_key in terraform.tfvars${NC}"
    exit 1
fi

echo -e "${GREEN}✓${NC} Found OpenWeather API key: ${API_KEY:0:4}...${API_KEY: -4}"
[ -n "$SLACK_WEBHOOK" ] && echo -e "${GREEN}✓${NC} Found Slack webhook URL"
[ -n "$SLACK_BOT_TOKEN" ] && echo -e "${GREEN}✓${NC} Found Slack bot token: ${SLACK_BOT_TOKEN:0:9}..."
[ -n "$SLACK_CHANNEL_ID" ] && echo -e "${GREEN}✓${NC} Found Slack channel ID: $SLACK_CHANNEL_ID"
[ -n "$HUE_BRIDGE_IP" ] && echo -e "${GREEN}✓${NC} Found Hue Bridge IP: $HUE_BRIDGE_IP"
[ -n "$DUCKDB_PASSWORD" ] && echo -e "${GREEN}✓${NC} Found DuckDB password"
echo ""

# Check if Hue proxy is running (if Hue Bridge is configured)
if [ -n "$HUE_BRIDGE_IP" ] && [ -n "$HUE_BRIDGE_PORT" ]; then
    echo "Checking Hue proxy status on port $HUE_BRIDGE_PORT..."
    if lsof -i :$HUE_BRIDGE_PORT > /dev/null 2>&1; then
        echo -e "${GREEN}✓${NC} Hue proxy is already running on port $HUE_BRIDGE_PORT"
    else
        echo -e "${YELLOW}⚠${NC}  Hue proxy not running, starting it now..."
        if [ -f "$PROJECT_ROOT/scripts/hue_proxy.py" ]; then
            # Start proxy in background
            python3 "$PROJECT_ROOT/scripts/hue_proxy.py" > /dev/null 2>&1 &
            sleep 2
            # Verify it started
            if lsof -i :$HUE_BRIDGE_PORT > /dev/null 2>&1; then
                echo -e "${GREEN}✓${NC} Hue proxy started successfully on port $HUE_BRIDGE_PORT"
            else
                echo -e "${YELLOW}⚠${NC}  Warning: Failed to start Hue proxy, continuing anyway..."
            fi
        else
            echo -e "${YELLOW}⚠${NC}  Warning: hue_proxy.py not found at $PROJECT_ROOT/scripts/hue_proxy.py"
        fi
    fi
    echo ""
fi

# Step 1: Clean .env file and stop services
echo "Step 1: Preparing for restart..."

# Stop all services (Airflow and Vault)
cd "$PROJECT_ROOT/infrastructure/docker"
docker compose down
docker compose -f docker-compose.vault.yml down
echo -e "${GREEN}✓${NC} All services stopped"
echo ""

# Step 2: Start Vault first
echo "Step 2: Starting Vault..."
docker compose -f docker-compose.vault.yml up -d
echo -e "${GREEN}✓${NC} Vault started"
cd "$PROJECT_ROOT"
echo ""

# Step 3: Wait for Vault to be ready
echo "Step 3: Waiting for Vault to be ready..."
max_attempts=30
attempt=0
while [ $attempt -lt $max_attempts ]; do
    if docker exec airflow-vault vault status > /dev/null 2>&1; then
        echo -e "${GREEN}✓${NC} Vault is ready"
        break
    fi
    echo -n "."
    sleep 2
    attempt=$((attempt + 1))
done

if [ $attempt -eq $max_attempts ]; then
    echo -e "${RED}❌ Error: Vault did not become ready in time${NC}"
    exit 1
fi

echo ""

# Step 4: Load secrets and connections into Vault
echo "Step 4: Loading secrets and connections into Vault..."

# Load OpenWeather API key variable
docker exec -e VAULT_TOKEN=dev-root-token airflow-vault \
    vault kv put secret/variables/openweather_api_key value="$API_KEY" > /dev/null
echo -e "  ${GREEN}✓${NC} OpenWeather API key variable loaded"

# Load Slack webhook URL variable (if configured in terraform.tfvars)
if [ -n "$SLACK_WEBHOOK" ]; then
    docker exec -e VAULT_TOKEN=dev-root-token airflow-vault \
        vault kv put secret/variables/slack_webhook_url value="$SLACK_WEBHOOK" > /dev/null
    echo -e "  ${GREEN}✓${NC} Slack webhook URL variable loaded"
else
    echo -e "  ${YELLOW}⚠${NC}  Slack webhook URL not configured (optional)"
fi

# Load SMTP connection (MailHog)
docker exec -e VAULT_TOKEN=dev-root-token airflow-vault \
    vault kv put secret/connections/smtp_default \
    conn_type=smtp \
    host=mailhog \
    port=1025 \
    login="" \
    password="" > /dev/null
echo -e "  ${GREEN}✓${NC} SMTP connection loaded"

# Load DuckDB connection (using password from terraform.tfvars)
docker exec -e VAULT_TOKEN=dev-root-token airflow-vault \
    vault kv put secret/connections/duckdb_default \
    conn_type=postgres \
    host=duckdb \
    port=5432 \
    login=postgres \
    password="$DUCKDB_PASSWORD" \
    schema="myduck" > /dev/null
echo -e "  ${GREEN}✓${NC} DuckDB connection loaded"

# Load OpenWeather API HTTP connection
docker exec -e VAULT_TOKEN=dev-root-token airflow-vault \
    vault kv put secret/connections/openweather_api \
    conn_type=http \
    host="https://api.openweathermap.org" \
    extra="{\"api_key\": \"$API_KEY\"}" > /dev/null
echo -e "  ${GREEN}✓${NC} OpenWeather API connection loaded"

# Load Slack connection if webhook URL is provided (from terraform.tfvars)
if [ -n "$SLACK_WEBHOOK" ]; then
    docker exec -e VAULT_TOKEN=dev-root-token airflow-vault \
        vault kv put secret/connections/slack \
        conn_type=slack \
        password="$SLACK_WEBHOOK" > /dev/null
    echo -e "  ${GREEN}✓${NC} Slack connection loaded"
fi

echo -e "${GREEN}✓${NC} All secrets and connections loaded into Vault"
echo ""

# Step 5: Start Airflow services (without Vault provider)
echo "Step 5: Starting Airflow services..."
echo "  Starting services with standard images (no Vault integration yet)..."
cd "$PROJECT_ROOT/infrastructure/docker"
docker compose up -d
cd "$PROJECT_ROOT"
echo -e "${GREEN}✓${NC} Airflow services started"
echo ""

# Step 6: Wait for Airflow initialization
echo "Step 6: Waiting for Airflow initialization..."
echo "  This may take 30-60 seconds..."
attempt=0
max_attempts=90
while [ $attempt -lt $max_attempts ]; do
    if [ "$(docker inspect -f '{{.State.Status}}' airflow-init 2>/dev/null)" = "exited" ]; then
        exit_code=$(docker inspect -f '{{.State.ExitCode}}' airflow-init)
        if [ "$exit_code" = "0" ]; then
            echo -e "${GREEN}✓${NC} Airflow initialization complete"
            break
        else
            echo -e "${RED}❌ Error: airflow-init failed with exit code $exit_code${NC}"
            echo "  Check logs with: docker compose logs airflow-init"
            exit 1
        fi
    fi
    echo -n "."
    sleep 2
    attempt=$((attempt + 1))
done

if [ $attempt -eq $max_attempts ]; then
    echo -e "${RED}❌ Error: Airflow init did not complete in time${NC}"
    exit 1
fi

echo ""

# Step 7: Wait for Airflow services to be healthy
echo "Step 7: Waiting for Airflow services to be healthy..."
attempt=0
max_attempts=30
while [ $attempt -lt $max_attempts ]; do
    if docker exec airflow-webserver airflow version > /dev/null 2>&1; then
        echo -e "${GREEN}✓${NC} Airflow webserver is healthy"
        break
    fi
    echo -n "."
    sleep 2
    attempt=$((attempt + 1))
done

if [ $attempt -eq $max_attempts ]; then
    echo -e "${RED}❌ Error: Airflow webserver did not become healthy${NC}"
    exit 1
fi

echo ""

# Step 8: Add connections to Airflow metadata database
echo "Step 8: Adding connections to Airflow metadata database..."

# Delete existing connections if they exist (ignore errors)
docker exec airflow-scheduler airflow connections delete openweather_api 2>/dev/null || true
docker exec airflow-scheduler airflow connections delete smtp_default 2>/dev/null || true
docker exec airflow-scheduler airflow connections delete duckdb_default 2>/dev/null || true

# Add OpenWeather API connection
echo -n "  Adding openweather_api connection..."
if docker exec airflow-scheduler airflow connections add openweather_api \
  --conn-type http \
  --conn-host "https://api.openweathermap.org" \
  --conn-extra "{\"api_key\": \"$API_KEY\"}" > /dev/null 2>&1; then
    echo -e " ${GREEN}✓${NC}"
else
    echo -e " ${RED}✗${NC}"
    echo -e "${RED}❌ Error: Failed to add openweather_api connection${NC}"
    exit 1
fi

# Add SMTP connection (MailHog)
echo -n "  Adding smtp_default connection..."
if docker exec airflow-scheduler airflow connections add smtp_default \
  --conn-type smtp \
  --conn-host mailhog \
  --conn-port 1025 > /dev/null 2>&1; then
    echo -e " ${GREEN}✓${NC}"
else
    echo -e " ${RED}✗${NC}"
fi

# Add DuckDB connection (using PostgreSQL wire protocol and password from terraform.tfvars)
echo -n "  Adding duckdb_default connection..."
if docker exec airflow-scheduler airflow connections add duckdb_default \
  --conn-type postgres \
  --conn-host duckdb \
  --conn-port 5432 \
  --conn-login postgres \
  --conn-password "$DUCKDB_PASSWORD" \
  --conn-schema myduck > /dev/null 2>&1; then
    echo -e " ${GREEN}✓${NC}"
else
    echo -e " ${RED}✗${NC}"
fi

echo -e "${GREEN}✓${NC} Connections added to Airflow metadata database"
echo ""

# Step 9: Add variables to Airflow metadata database
echo "Step 9: Adding variables to Airflow metadata database..."

# Add OpenWeather API key variable
echo -n "  Adding openweather_api_key variable..."
if docker exec airflow-scheduler airflow variables set openweather_api_key "$API_KEY" > /dev/null 2>&1; then
    echo -e " ${GREEN}✓${NC}"
else
    echo -e " ${RED}✗${NC}"
fi

# Add Slack webhook URL variable (if configured in terraform.tfvars)
if [ -n "$SLACK_WEBHOOK" ]; then
    echo -n "  Adding slack_webhook_url variable..."
    if docker exec airflow-scheduler airflow variables set slack_webhook_url "$SLACK_WEBHOOK" > /dev/null 2>&1; then
        echo -e " ${GREEN}✓${NC}"
    else
        echo -e " ${RED}✗${NC}"
    fi
else
    echo -e "  ${YELLOW}⚠${NC}  Slack webhook URL not configured (skipped)"
fi

# Add DuckDB password variable
if [ -n "$DUCKDB_PASSWORD" ]; then
    echo -n "  Adding duckdb_password variable..."
    if docker exec airflow-scheduler airflow variables set duckdb_password "$DUCKDB_PASSWORD" > /dev/null 2>&1; then
        echo -e " ${GREEN}✓${NC}"
    else
        echo -e " ${RED}✗${NC}"
    fi
fi

# Add Philips Hue bridge configuration (if available in terraform.tfvars)
if [ -n "$HUE_BRIDGE_IP" ]; then
    echo -n "  Adding hue_bridge_ip variable..."
    if docker exec airflow-scheduler airflow variables set hue_bridge_ip "$HUE_BRIDGE_IP" > /dev/null 2>&1; then
        echo -e " ${GREEN}✓${NC}"
    else
        echo -e " ${RED}✗${NC}"
    fi
else
    echo -e "  ${YELLOW}⚠${NC}  Hue Bridge IP not configured (skipped)"
fi

if [ -n "$HUE_API_KEY" ]; then
    echo -n "  Adding hue_api_key variable..."
    if docker exec airflow-scheduler airflow variables set hue_api_key "$HUE_API_KEY" > /dev/null 2>&1; then
        echo -e " ${GREEN}✓${NC}"
    else
        echo -e " ${RED}✗${NC}"
    fi
fi

if [ -n "$HUE_LIGHT_IDS" ]; then
    echo -n "  Adding hue_light_ids variable..."
    if docker exec airflow-scheduler airflow variables set hue_light_ids "$HUE_LIGHT_IDS" > /dev/null 2>&1; then
        echo -e " ${GREEN}✓${NC}"
    else
        echo -e " ${RED}✗${NC}"
    fi
fi

if [ -n "$HUE_GROUP_ID" ]; then
    echo -n "  Adding hue_group_id variable..."
    if docker exec airflow-scheduler airflow variables set hue_group_id "$HUE_GROUP_ID" > /dev/null 2>&1; then
        echo -e " ${GREEN}✓${NC}"
    else
        echo -e " ${RED}✗${NC}"
    fi
fi

if [ -n "$HUE_BRIDGE_PORT" ]; then
    echo -n "  Adding hue_bridge_port variable..."
    if docker exec airflow-scheduler airflow variables set hue_bridge_port "$HUE_BRIDGE_PORT" > /dev/null 2>&1; then
        echo -e " ${GREEN}✓${NC}"
    else
        echo -e " ${RED}✗${NC}"
    fi
fi

if [ -n "$CHRISTMAS_LIGHTS_INSIDE_GROUP_ID" ]; then
    echo -n "  Adding christmas_lights_inside_group_id variable..."
    if docker exec airflow-scheduler airflow variables set christmas_lights_inside_group_id "$CHRISTMAS_LIGHTS_INSIDE_GROUP_ID" > /dev/null 2>&1; then
        echo -e " ${GREEN}✓${NC}"
    else
        echo -e " ${RED}✗${NC}"
    fi
fi

if [ -n "$CHRISTMAS_LIGHTS_OUTSIDE_GROUP_ID" ]; then
    echo -n "  Adding christmas_lights_outside_group_id variable..."
    if docker exec airflow-scheduler airflow variables set christmas_lights_outside_group_id "$CHRISTMAS_LIGHTS_OUTSIDE_GROUP_ID" > /dev/null 2>&1; then
        echo -e " ${GREEN}✓${NC}"
    else
        echo -e " ${RED}✗${NC}"
    fi
fi

# Add DAG schedule variables (optional, will use defaults if not set)
FETCH_WEATHER_SCHEDULE=$(grep "^fetch_weather_schedule" "$PROJECT_ROOT/infrastructure/opentofu/terraform.tfvars" 2>/dev/null | cut -d'"' -f2)

if [ -n "$FETCH_WEATHER_SCHEDULE" ]; then
    echo -n "  Adding fetch_weather_schedule variable..."
    if docker exec airflow-scheduler airflow variables set fetch_weather_schedule "$FETCH_WEATHER_SCHEDULE" > /dev/null 2>&1; then
        echo -e " ${GREEN}✓${NC}"
    else
        echo -e " ${RED}✗${NC}"
    fi
fi

# Add Slack bot token and channel ID for file uploads (optional)
if [ -n "$SLACK_BOT_TOKEN" ]; then
    echo -n "  Adding slack_bot_token variable..."
    if docker exec airflow-scheduler airflow variables set slack_bot_token "$SLACK_BOT_TOKEN" > /dev/null 2>&1; then
        echo -e " ${GREEN}✓${NC}"
    else
        echo -e " ${RED}✗${NC}"
    fi
fi

if [ -n "$SLACK_CHANNEL_ID" ]; then
    echo -n "  Adding slack_channel_id variable..."
    if docker exec airflow-scheduler airflow variables set slack_channel_id "$SLACK_CHANNEL_ID" > /dev/null 2>&1; then
        echo -e " ${GREEN}✓${NC}"
    else
        echo -e " ${RED}✗${NC}"
    fi
fi

echo -e "${GREEN}✓${NC} Variables added to Airflow metadata database"
echo ""

# Step 10: Initialize DuckDB schema
echo "Step 10: Initializing DuckDB schema..."

# Wait for DuckDB to be ready (using password from terraform.tfvars)
attempt=0
max_attempts=15
while [ $attempt -lt $max_attempts ]; do
    if docker exec -e PGPASSWORD="$DUCKDB_PASSWORD" airflow-duckdb psql -h localhost -U postgres -d myduck -c "SELECT 1;" > /dev/null 2>&1; then
        echo -e "  ${GREEN}✓${NC} DuckDB is ready"
        break
    fi
    echo -n "."
    sleep 2
    attempt=$((attempt + 1))
done

if [ $attempt -eq $max_attempts ]; then
    echo -e "${RED}❌ Error: DuckDB did not become ready${NC}"
    exit 1
fi

# Create weather_observations table
echo "  Creating weather_observations table..."
if docker exec -i -e PGPASSWORD="$DUCKDB_PASSWORD" airflow-duckdb psql -h localhost -U postgres -d myduck < "$PROJECT_ROOT/infrastructure/sql/fetch-weather-data/duckdb/ddl/create_weather_observations.sql" > /dev/null 2>&1; then
    echo -e "  ${GREEN}✓${NC} weather_observations table created"
else
    echo -e "  ${YELLOW}⚠${NC}  Table creation failed (may already exist)"
fi

# Create hue_state_observations table
echo "  Creating hue_state_observations table..."
if docker exec -i -e PGPASSWORD="$DUCKDB_PASSWORD" airflow-duckdb psql -h localhost -U postgres -d myduck < "$PROJECT_ROOT/infrastructure/sql/hue-state/duckdb/ddl/create_hue_state_observations.sql" > /dev/null 2>&1; then
    echo -e "  ${GREEN}✓${NC} hue_state_observations table created"
else
    echo -e "  ${YELLOW}⚠${NC}  Table creation failed (may already exist)"
fi

echo -e "${GREEN}✓${NC} DuckDB schema initialized"
echo ""

# Step 11: Install Vault provider in all Airflow containers
echo "Step 11: Installing Vault provider in Airflow containers..."
echo "  Provider will be available for DAG use (but NOT for secrets backend integration)"

# Install in each container
for container in airflow-webserver airflow-scheduler airflow-worker airflow-triggerer; do
    echo -n "  Installing in $container..."
    if docker exec $container /home/airflow/.local/bin/pip install --no-cache-dir apache-airflow-providers-hashicorp>=3.7.0 > /dev/null 2>&1; then
        echo -e " ${GREEN}✓${NC}"
    else
        echo -e " ${RED}✗${NC}"
        echo -e "${RED}❌ Error: Failed to install provider in $container${NC}"
        exit 1
    fi
done

echo -e "${GREEN}✓${NC} Vault provider installed in all containers"
echo ""

# Step 11.5: Install visualization packages in all Airflow containers
echo "Step 11.5: Installing visualization packages in Airflow containers..."
echo "  Packages: matplotlib, plotly, seaborn, pandas"

# Install in each container
for container in airflow-webserver airflow-scheduler airflow-worker airflow-triggerer; do
    echo -n "  Installing in $container..."
    if docker exec $container /home/airflow/.local/bin/pip install --no-cache-dir matplotlib plotly seaborn pandas > /dev/null 2>&1; then
        echo -e " ${GREEN}✓${NC}"
    else
        echo -e " ${RED}✗${NC}"
        echo -e "${YELLOW}⚠${NC}  Warning: Failed to install visualization packages in $container (non-critical)"
    fi
done

echo -e "${GREEN}✓${NC} Visualization packages installation complete"
echo ""

# Step 12: Verify provider installation
echo "Step 12: Verifying provider installation..."
if docker exec airflow-webserver python -c "from airflow.providers.hashicorp.secrets.vault import VaultBackend; print('Vault provider available')" 2>/dev/null; then
    echo -e "${GREEN}✓${NC} Vault provider loaded successfully"
else
    echo -e "${RED}❌ Error: Vault provider not available${NC}"
    exit 1
fi

echo ""

# Step 13: Verify Vault connectivity
echo "Step 13: Verifying Vault connectivity..."
STORED_KEY=$(docker exec -e VAULT_TOKEN=dev-root-token airflow-vault \
    vault kv get -field=value secret/variables/openweather_api_key 2>/dev/null)

if [ "$STORED_KEY" = "$API_KEY" ]; then
    echo -e "${GREEN}✓${NC} Verification successful! API key matches."
else
    echo -e "${RED}❌ Error: Stored key does not match${NC}"
    exit 1
fi

echo ""
echo "=========================================="
echo -e "${GREEN}✅ System restart complete!${NC}"
echo "=========================================="
echo ""
echo "Services are now available at:"
echo "  • Airflow Web UI:  http://localhost:8080"
echo "    Credentials:     airflow / airflow123"
echo ""
echo "  • Vault UI:        http://localhost:8200"
echo "    Token:           dev-root-token"
echo ""
echo "  • MailHog UI:      http://localhost:8025"
echo ""
echo "  • JupyterLab:      http://localhost:8888"
echo "    Token:           airflow"
echo ""
echo "Connections in Airflow metadata database:"
echo "    • openweather_api (HTTP - includes API key in extra)"
echo "    • smtp_default (SMTP - MailHog)"
echo "    • duckdb_default (PostgreSQL - DuckDB wire protocol)"
[ -n "$SLACK_WEBHOOK" ] && echo "    • slack (Slack webhooks from terraform.tfvars)"
echo ""
echo "Variables in Airflow metadata database:"
echo "    • openweather_api_key (OpenWeatherMap API key)"
[ -n "$SLACK_WEBHOOK" ] && echo "    • slack_webhook_url (Slack webhook from terraform.tfvars)"
[ -n "$DUCKDB_PASSWORD" ] && echo "    • duckdb_password (DuckDB password from terraform.tfvars)"
[ -n "$HUE_BRIDGE_IP" ] && echo "    • hue_bridge_ip (Hue Bridge IP from terraform.tfvars)"
[ -n "$HUE_API_KEY" ] && echo "    • hue_api_key (Hue API key from terraform.tfvars)"
[ -n "$HUE_GROUP_ID" ] && echo "    • hue_group_id (Hue group ID from terraform.tfvars)"
[ -n "$HUE_LIGHT_IDS" ] && echo "    • hue_light_ids (Hue light IDs from terraform.tfvars)"
[ -n "$HUE_BRIDGE_PORT" ] && echo "    • hue_bridge_port (Hue Bridge port from terraform.tfvars)"
echo ""
echo "Secrets in Vault (for reference):"
echo "  Variables:"
echo "    • openweather_api_key"
[ -n "$SLACK_WEBHOOK" ] && echo "    • slack_webhook_url (if configured)"
echo "  Connections (also in Airflow DB):"
echo "    • smtp_default, duckdb_default, openweather_api"
[ -n "$SLACK_WEBHOOK" ] && echo "    • slack (if configured)"
echo ""
echo "Use connections in DAGs (from Airflow metadata):"
echo "  from airflow.providers.http.operators.http import SimpleHttpOperator"
echo "  from airflow.providers.postgres.hooks.postgres import PostgresHook"
echo "  "
echo "  # OpenWeather API (includes API key from connection)"
echo "  SimpleHttpOperator("
echo "    http_conn_id='openweather_api',"
echo "    endpoint='/data/2.5/weather',"
echo "    data={'q': 'London'}"
echo "  )"
echo "  "
echo "  # DuckDB"
echo "  PostgresHook(postgres_conn_id='duckdb_default')"
echo ""
echo "Access Vault secrets programmatically (if needed):"
echo "  from airflow.providers.hashicorp.hooks.vault import VaultHook"
echo "  hook = VaultHook(vault_conn_id='vault_default')"
echo "  secret = hook.get_secret('secret/variables/openweather_api_key')"
echo ""
echo -e "${YELLOW}Important Limitations:${NC}"
echo "  • Vault provider is installed at RUNTIME (not baked into image)"
echo "  • Provider is LOST on container restart - rerun this script after 'docker compose down'"
echo "  • Vault secrets backend integration is NOT enabled (unreliable with standard images)"
echo "  • Must access Vault secrets programmatically from DAG code (see examples above)"
echo "  • Vault is in dev mode - secrets lost on Vault restart"
echo ""
