# OpenTofu Slack Configuration

This document explains how to use OpenTofu to configure Slack notifications for Airflow deployments.

## Overview

The OpenTofu configuration now includes:
- **Slack webhook URL variable** (`slack_webhook_url`)
- **Environment variable** passing to Docker
- **Airflow variable** automatic setup
- **Slack connection** automatic creation

## Configuration

### 1. Add Slack Webhook URL to terraform.tfvars

Create or update your `terraform.tfvars` file (or pass via `-var` flag):

```hcl
# Slack incoming webhook URL for alerts and reports
slack_webhook_url = "https://hooks.slack.com/services/YOUR/SLACK/WEBHOOK"
```

**Or** use environment variable:
```bash
export TF_VAR_slack_webhook_url="https://hooks.slack.com/services/..."
```

**Or** pass directly to tofu apply:
```bash
tofu apply -var="slack_webhook_url=https://hooks.slack.com/services/..."
```

### 2. What Gets Configured Automatically

When you run `tofu apply` with a Slack webhook URL:

#### Environment Variable
- `SLACK_WEBHOOK_URL` is added to `.env` file
- Available to all Docker services
- Used by DAG configuration

#### Airflow Variable
- `slack_webhook_url` variable is created in Airflow
- Used by DAG at runtime
- Encrypted in Airflow metadata database

#### Slack Connection
- `slack` connection is created in Airflow
- Connection type: `slack`
- Webhook URL stored securely as connection password

## Usage

### Deployment with Slack Configured

```bash
cd infrastructure/opentofu

# Option 1: Using tfvars file
tofu apply -var-file=terraform.tfvars

# Option 2: Using environment variable
export TF_VAR_slack_webhook_url="https://hooks.slack.com/services/..."
tofu apply

# Option 3: Using command line
tofu apply \
  -var="slack_webhook_url=https://hooks.slack.com/services/..." \
  -var="openweather_api_key=YOUR_KEY" \
  -var="airflow_password=YOUR_PASSWORD"
```

### Deployment Without Slack

If you don't have a Slack webhook URL or want to skip Slack setup:

```bash
tofu apply \
  -var="slack_webhook_url=" \
  -var="openweather_api_key=YOUR_KEY" \
  -var="airflow_password=YOUR_PASSWORD"
```

The configuration will skip Slack connection setup and log:
```
ⓘ Slack webhook URL not provided - skipping Slack connection setup
```

## What Gets Created

### 1. Environment Variable (in `.env`)
```
SLACK_WEBHOOK_URL=https://hooks.slack.com/services/...
```

### 2. Airflow Variable (in Airflow metadata DB)
```
Name: slack_webhook_url
Value: https://hooks.slack.com/services/...
Type: String (encrypted)
```

### 3. Slack Connection (in Airflow metadata DB)
```
Connection ID: slack
Connection Type: slack
Password: https://hooks.slack.com/services/...
```

## Variable Definition

From `infrastructure/opentofu/variables.tf`:

```hcl
variable "slack_webhook_url" {
  description = "Slack incoming webhook URL for alerts and reports"
  type        = string
  default     = ""
  sensitive   = true
}
```

**Properties**:
- **Type**: String
- **Default**: Empty (optional)
- **Sensitive**: Yes (won't be logged or shown in output)
- **Required**: No

## Full Deployment Example

Here's a complete example deploying the infrastructure with Slack:

```bash
cd infrastructure/opentofu

# Create terraform.tfvars with all settings
cat > terraform.tfvars <<EOF
airflow_password = "your_secure_password"
openweather_api_key = "your_openweather_key"
slack_webhook_url = "https://hooks.slack.com/services/YOUR/SLACK/WEBHOOK"
temperature_unit = "fahrenheit"
wind_speed_unit = "mph"
EOF

# Apply configuration
tofu init
tofu plan
tofu apply
```

## Updating Slack Webhook URL

To update the Slack webhook URL on an existing deployment:

```bash
# Update terraform.tfvars
vim terraform.tfvars

# Apply changes
tofu apply
```

OpenTofu will:
1. Update the `.env` file with the new URL
2. Update the Airflow variable with the new URL
3. Recreate the Slack connection with the new URL
4. Restart Docker services (if needed)

## Verification

After deployment, verify the Slack configuration:

```bash
# Check environment variable
grep SLACK_WEBHOOK_URL infrastructure/docker/.env

# Check Airflow variable
docker compose -f infrastructure/docker/docker-compose.yml \
  exec -T airflow-webserver airflow variables get slack_webhook_url

# Check Slack connection
docker compose -f infrastructure/docker/docker-compose.yml \
  exec -T airflow-webserver airflow connections get slack
```

## Testing Slack Integration

After deployment, test the Slack integration:

```bash
# Trigger the weather DAG
docker compose -f infrastructure/docker/docker-compose.yml \
  exec airflow-scheduler airflow dags trigger fetch_weather_data

# Check logs for Slack messages
docker compose -f infrastructure/docker/docker-compose.yml \
  logs -f airflow-scheduler | grep -i slack
```

Messages should appear in your Slack channel if Slack is configured.

## Cleanup

To remove Slack configuration:

```bash
# Option 1: Set webhook URL to empty
tofu apply -var="slack_webhook_url="

# Option 2: Destroy and redeploy without Slack
tofu destroy
# Then deploy again without slack_webhook_url variable
```

## Troubleshooting

### Slack webhook not being used

**Issue**: Slack webhook URL is configured in OpenTofu but not being used.

**Solution**:
1. Verify environment variable: `echo $TF_VAR_slack_webhook_url`
2. Check `.env` file: `grep SLACK_WEBHOOK_URL infrastructure/docker/.env`
3. Verify Airflow variable: `airflow variables get slack_webhook_url`
4. Restart containers: `docker compose -f infrastructure/docker/docker-compose.yml restart`

### Slack connection not created

**Issue**: Slack connection doesn't exist in Airflow after deployment.

**Solution**:
1. Check if webhook URL was provided: `echo $TF_VAR_slack_webhook_url`
2. View OpenTofu logs: `tofu apply -var="slack_webhook_url=..." -no-color 2>&1 | grep -i slack`
3. Manually create connection: `airflow connections add slack --conn-type slack --conn-password "URL"`

### Slack integration not working after redeployment

**Issue**: Slack works locally but not after redeploying with OpenTofu.

**Solution**:
1. Verify webhook URL is passed to OpenTofu
2. Check Docker logs: `docker compose logs airflow-scheduler | grep slack`
3. Verify DAG can import Slack module: `docker exec docker-airflow-webserver-1 python -c "from common.slack_notifications import SlackNotifier"`
4. Check Airflow variable: `airflow variables list | grep slack`

## OpenTofu State Management

The Slack webhook URL is stored in OpenTofu state. Be careful with:

1. **State file security**: Keep `terraform.tfstate` private (add to `.gitignore`)
2. **Sensitive values**: Slack webhook URLs are marked as sensitive in OpenTofu
3. **State sharing**: Don't share state files publicly
4. **State backup**: Backup OpenTofu state for recovery

## Configuration Files

### Modified Files

1. **infrastructure/opentofu/variables.tf**
   - Added `slack_webhook_url` variable

2. **infrastructure/opentofu/main.tf**
   - Added `SLACK_WEBHOOK_URL` to environment variables
   - Added `slack_webhook_url` to Airflow variables section
   - Added `configure_slack_connection` resource
   - Updated triggers in `configure_airflow` resource

## Best Practices

1. **Use environment variables**: Don't hardcode webhook URLs in `.tfvars`
   ```bash
   export TF_VAR_slack_webhook_url="https://hooks.slack.com/services/..."
   tofu apply
   ```

2. **Keep state secure**: Use remote state backend in production
   ```hcl
   terraform {
     backend "s3" {
       bucket = "your-state-bucket"
       key    = "airflow/terraform.tfstate"
     }
   }
   ```

3. **Validate before applying**:
   ```bash
   tofu plan
   # Review changes before applying
   ```

4. **Document your configuration**:
   ```bash
   tofu output > deployment-info.txt
   ```

## References

- [OpenTofu Documentation](https://opentofu.org/docs/)
- [Airflow Variables API](https://airflow.apache.org/docs/apache-airflow/stable/concepts/variables.html)
- [Airflow Connections API](https://airflow.apache.org/docs/apache-airflow/stable/concepts/connections.html)
- [Slack Incoming Webhooks](https://api.slack.com/messaging/webhooks)

## Summary

The OpenTofu configuration now fully supports Slack webhook setup:
- ✅ Variable for webhook URL
- ✅ Environment variable configuration
- ✅ Airflow variable automatic setup
- ✅ Slack connection creation
- ✅ Optional (skips if not provided)
- ✅ Automatic updates on redeploy

This ensures Slack notifications work out of the box on fresh deployments!
