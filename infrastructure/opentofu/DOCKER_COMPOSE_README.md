# OpenTofu Docker Compose Management

This directory contains OpenTofu configuration to manage the entire Docker Compose stack for Airflow, including environment files, service orchestration, and Airflow configuration.

## Overview

Instead of manually running `docker-compose up` and `bash scripts/deploy.sh`, OpenTofu automates the entire setup:

1. **Generates .env file** - From variables with sensitive values
2. **Starts Docker services** - Via docker-compose
3. **Waits for services** - Ensures all are healthy
4. **Initializes database** - Runs migrations
5. **Configures Airflow** - Sets variables and connections

## Quick Start

### Step 1: Copy and Configure Variables

```bash
cd infrastructure/opentofu

# Copy the example file
cp terraform.tfvars.example terraform.tfvars

# Edit with your values
nano terraform.tfvars
```

**Required values to change:**
- `openweather_api_key` - Get from https://openweathermap.org/api
- `airflow_password` - Your Airflow web UI password
- `postgres_password` - PostgreSQL password
- `duckdb_password` - DuckDB password

**Optional values:**
- `sms_recipients` - SMS alert recipients
- `temperature_unit` - fahrenheit or celsius
- `wind_speed_unit` - mph or kph

### Step 2: Initialize OpenTofu

```bash
tofu init
```

This downloads the required providers.

### Step 3: Plan the Deployment

```bash
tofu plan
```

Review what will be created/changed.

### Step 4: Apply the Configuration

```bash
tofu apply
```

This will:
- Create the .env file
- Start all Docker services
- Wait for services to be healthy
- Initialize the database
- Configure Airflow

**Note**: If you get a Docker container removal error, this is usually a timing issue. Simply run `tofu apply` again to complete the deployment.

### Step 5: View Deployment Information

```bash
# Show all outputs
tofu output

# Show specific output
tofu output airflow_webui_url
tofu output postgres_connection
tofu output sms_recipients_summary
```

## File Structure

```
infrastructure/opentofu/
├── main.tf                         # Main configuration
├── variables.tf                    # Variable definitions
├── outputs.tf                      # Output values
├── terraform.tfvars.example        # Example configuration
├── DOCKER_COMPOSE_README.md        # This file
├── .terraform/                     # OpenTofu working directory (auto-created)
├── terraform.tfstate               # State file (DO NOT COMMIT)
└── fetch-weather-data/             # Other OpenTofu modules
```

## Configuration File (.env)

OpenTofu automatically generates `infrastructure/docker/.env` from variables in `terraform.tfvars`:

**Before:**
```bash
# Manual .env setup needed
export AIRFLOW_UID=50000
export _AIRFLOW_WWW_USER_PASSWORD=mypassword
```

**After (OpenTofu):**
```hcl
# terraform.tfvars
airflow_uid = 50000
airflow_password = "mypassword"
```

OpenTofu creates the .env file automatically with all variables.

## Managing Environment Variables

### Add a New Variable

1. **Add to `variables.tf`:**
   ```hcl
   variable "my_new_var" {
     description = "Description of variable"
     type        = string
     default     = "default_value"
   }
   ```

2. **Add to `main.tf` locals:**
   ```hcl
   locals {
     env_vars = {
       # ... existing vars ...
       MY_NEW_VAR = var.my_new_var
     }
   }
   ```

3. **Add to `terraform.tfvars`:**
   ```hcl
   my_new_var = "value"
   ```

4. **Apply changes:**
   ```bash
   tofu apply
   ```

### Update a Variable

Simply change the value in `terraform.tfvars` and run:

```bash
tofu apply
```

OpenTofu will detect changes and update accordingly.

## Outputs Explained

### Service URLs
```bash
tofu output services_urls
```

Shows URLs for all services:
- Airflow Web UI
- MailHog (email testing)
- PostgreSQL
- DuckDB
- Redis

### Database Connections
```bash
tofu output postgres_connection
tofu output duckdb_connection
```

Shows connection details (sensitive - passwords hidden in output but available to code).

### Command Examples
```bash
tofu output database_connection_commands
tofu output docker_compose_commands
tofu output verification_commands
```

Helpful commands for testing and troubleshooting.

### Weather Configuration Summary
```bash
tofu output weather_service_config
tofu output sms_recipients_summary
```

Shows your weather pipeline configuration and SMS recipients (with redacted phone numbers).

## Common Tasks

### Start Fresh Deployment

```bash
cd infrastructure/opentofu

# Initialize
tofu init

# Review what will be deployed
tofu plan

# Deploy everything
tofu apply

# Get access information
tofu output
```

### Update Configuration

```bash
# Edit variables
nano terraform.tfvars

# Apply changes
tofu apply
```

### View Deployment Status

```bash
# Show all outputs
tofu output

# Show specific value
tofu output airflow_webui_url
tofu output airflow_webui_credentials
```

### Add SMS Recipients

```bash
# Edit terraform.tfvars
nano terraform.tfvars

# Add to sms_recipients array:
# sms_recipients = [
#   { phone = "2025551234", provider = "verizon" },
#   { phone = "4155551234", provider = "tmobile" }
# ]

# Apply
tofu apply
```

### Change Temperature/Wind Units

```bash
# Edit terraform.tfvars
nano terraform.tfvars

# Change:
temperature_unit = "celsius"  # or "fahrenheit"
wind_speed_unit = "kph"       # or "mph"

# Apply
tofu apply
```

### Verify Services Are Running

```bash
# Show service status
docker-compose -f infrastructure/docker/docker-compose.yml ps

# Or use terraform output
tofu output docker_compose_commands
```

### Access Databases

```bash
# Get connection commands
tofu output database_connection_commands

# Connect to DuckDB
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck

# Connect to PostgreSQL
PGPASSWORD=airflow psql -h localhost -p 5432 -U airflow -d airflow
```

### Stop Everything

```bash
# Destroy all infrastructure
tofu destroy

# This will stop all Docker containers and remove volumes
```

## State Management

OpenTofu maintains state in `terraform.tfstate`:

```bash
# View state
tofu show

# Get specific value from state
tofu output postgres_password

# Backup state
cp terraform.tfstate terraform.tfstate.backup
```

**Important:** Do NOT commit `terraform.tfstate` to git (contains secrets).

## Sensitive Values

Some outputs are marked as sensitive:

```bash
# These won't show in terminal output
tofu output airflow_webui_credentials
tofu output postgres_connection
tofu output credentials_summary

# But you can still access them in code or with raw format
tofu output -raw postgres_connection | jq .password
```

## Troubleshooting

### Services won't start

```bash
# Check Docker status
docker-compose -f infrastructure/docker/docker-compose.yml logs

# Verify .env file was created
cat infrastructure/docker/.env

# Reapply configuration
tofu apply
```

### Password or API key errors

```bash
# Verify values in terraform.tfvars
nano terraform.tfvars

# Reapply with changes
tofu apply
```

### OpenWeatherMap API key not set in Airflow

```bash
# Check if Airflow is ready
docker compose -f infrastructure/docker/docker-compose.yml ps

# Wait a bit and reapply
sleep 30
tofu apply
```

### Need to recreate everything

```bash
# Destroy
tofu destroy

# Remove state files
rm terraform.tfstate*

# Redeploy
tofu init
tofu apply
```

## SMTP Configuration

OpenTofu automatically configures Airflow's email system:

- **SMTP Host**: `localhost` (MailHog in Docker)
- **SMTP Port**: `1025` (MailHog SMTP port)
- **Connection ID**: `smtp_default` (for Airflow connections)

This eliminates the deprecation warning about fetching SMTP credentials from configuration variables. The system uses an Airflow connection for proper credential management.

## Best Practices

1. **Use `terraform.tfvars.example`** - Never commit actual `terraform.tfvars`
2. **Backup sensitive values** - Keep passwords in a password manager
3. **Use strong passwords** - Change defaults for production
4. **Version control** - Commit `.tf` files but NOT `.tfstate`
5. **Review plans** - Always run `tofu plan` before `tofu apply`
6. **Document changes** - Update `terraform.tfvars.example` with new variables

## Integration with Scripts

You can still use the shell scripts alongside OpenTofu:

```bash
# Deploy with OpenTofu
tofu apply

# Or manually with script (if you prefer)
bash scripts/deploy.sh

# Both approaches result in the same deployed system
```

## Variables Reference

### Required Variables
- `openweather_api_key` - OpenWeatherMap API key

### Optional Variables with Defaults
- `airflow_uid` (default: 50000)
- `airflow_user` (default: airflow)
- `airflow_password` (required if not set)
- `postgres_user` (default: airflow)
- `postgres_password` (default: airflow)
- `duckdb_password` (default: duckdb)
- `temperature_unit` (default: fahrenheit)
- `wind_speed_unit` (default: mph)
- `sms_recipients` (default: [])

See `variables.tf` for complete list and validation rules.

## Next Steps

After deployment:

1. **Access Airflow UI** - Get URL from `tofu output airflow_webui_url`
2. **Enable Weather DAG** - Log in and toggle `fetch_weather_data` on
3. **Configure SMS** (optional) - Check `tofu output sms_recipients_summary`
4. **Query DuckDB** - Use connection string from `tofu output`

## See Also

- [Main README](../../README.md)
- [Local Setup Guide](../../docs/local-setup.md)
- [SMS Alerts Configuration](../../docs/sms-alerts-setup.md)
- [OpenTofu Documentation](https://opentofu.org/docs/)
