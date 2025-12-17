# Complete System Startup Guide

This guide shows you how to start the entire Airflow system from scratch with all secrets automatically loaded into Vault.

## Overview

When you follow this guide, the system will:
1. Start all Docker services (Airflow, Vault, PostgreSQL, Redis, DuckDB, MailHog)
2. Automatically load the OpenWeather API key into Vault
3. Configure Airflow to pull secrets from Vault
4. Make secrets available to all DAGs

## Prerequisites

- Docker and Docker Compose installed
- OpenTofu installed (`brew install opentofu` on macOS)
- OpenWeather API key (get one free at https://openweathermap.org/api)

## Complete Restart Process

### Step 1: Stop and Clean Everything (Optional)

If you want a completely fresh start:

```bash
cd infrastructure/docker
docker compose down -v

# This removes:
# - All containers
# - All volumes (including databases and Vault data)
# - Network
```

### Step 2: Configure Your Variables

Edit `infrastructure/opentofu/terraform.tfvars` and set your OpenWeather API key:

```hcl
# OpenWeatherMap API Key
openweather_api_key = "your-api-key-here"
```

**Important**: This file contains your secrets. Never commit it to git!

### Step 3: Run OpenTofu to Start Everything

```bash
cd infrastructure/opentofu

# Initialize OpenTofu (first time only, or after clean)
tofu init

# Plan the deployment (review what will happen)
tofu plan

# Apply the configuration
tofu apply
```

This will:
1. ✅ Start Docker Compose services
2. ✅ Wait for services to be healthy
3. ✅ Store the OpenWeather API key in Vault at `secret/variables/openweather_api_key`
4. ✅ Initialize the Airflow database
5. ✅ Create the Airflow admin user

### Step 4: Enable Vault Secrets Backend

After the first successful startup, enable Vault integration in Airflow:

1. Edit `infrastructure/docker/.env` and add:
   ```env
   AIRFLOW__SECRETS__BACKEND=airflow.providers.hashicorp.vault.secrets.vault.VaultBackend
   AIRFLOW__SECRETS__BACKEND_KWARGS={"connections_path": "connections", "variables_path": "variables", "config_path": null, "url": "http://vault:8200", "token": "dev-root-token", "mount_point": "secret"}
   ```

2. Restart Airflow:
   ```bash
   cd infrastructure/docker
   docker compose restart
   ```

### Step 5: Verify Everything Works

1. **Check Vault has the API key**:
   ```bash
   docker exec -e VAULT_TOKEN=dev-root-token airflow-vault \
     vault kv get secret/variables/openweather_api_key
   ```

2. **Access Airflow Web UI**: http://localhost:8080
   - Username: `airflow`
   - Password: `airflow123` (or what you set in terraform.tfvars)

3. **Test the Vault integration**:
   - Navigate to the `test_vault_openweather` DAG
   - Trigger it manually
   - Check the logs to confirm the API key was retrieved from Vault

## Quick Restart (When System is Already Set Up)

If you just want to restart existing services:

```bash
cd infrastructure/docker

# Stop services
docker compose down

# Start services
docker compose up -d
```

**Note**: Since Vault runs in dev mode, it stores data in memory. When you run `docker compose down`, all Vault data is lost. You need to re-run `tofu apply` to restore secrets to Vault.

## Persistent Restart (Preserving Vault Data)

If you want to preserve Vault data between restarts:

```bash
cd infrastructure/docker

# Restart services without removing volumes
docker compose restart
```

This keeps all data intact, including Vault secrets.

## Using Secrets in Your DAGs

Once the system is running with Vault integration enabled, use secrets in your DAGs:

```python
from airflow.models import Variable

# Automatically retrieved from Vault
api_key = Variable.get("openweather_api_key")
```

No hardcoding needed! The secret is securely stored in Vault and automatically retrieved by Airflow.

## Architecture Flow

```
┌─────────────────────────────────────────────────────────────┐
│ 1. tofu apply                                               │
│    ├─ Starts Docker Compose (all services)                 │
│    ├─ Waits for Vault to be ready                          │
│    └─ Stores openweather_api_key in Vault                  │
└─────────────────────────────────────────────────────────────┘
                            ↓
┌─────────────────────────────────────────────────────────────┐
│ 2. Vault Storage                                            │
│    Path: secret/variables/openweather_api_key               │
│    Value: { "value": "your-api-key" }                       │
└─────────────────────────────────────────────────────────────┘
                            ↓
┌─────────────────────────────────────────────────────────────┐
│ 3. Airflow Retrieval (when Vault backend enabled)          │
│    Variable.get("openweather_api_key")                      │
│    ├─ Checks local cache                                   │
│    ├─ Queries Vault backend                                │
│    └─ Returns secret value to DAG                          │
└─────────────────────────────────────────────────────────────┘
```

## Troubleshooting

### Problem: Vault loses data after restart

**Cause**: Vault is running in dev mode with in-memory storage.

**Solution**: After `docker compose down`, run `tofu apply` again to reload secrets into Vault.

### Problem: Airflow can't retrieve secrets from Vault

**Cause**: Vault secrets backend not enabled.

**Solution**: Check that `AIRFLOW__SECRETS__BACKEND` is set in `.env` and restart services.

### Problem: "No module named 'airflow.providers.hashicorp.vault'"

**Cause**: HashiCorp provider not installed.

**Solution**: The `_PIP_ADDITIONAL_REQUIREMENTS` environment variable should be set to `apache-airflow-providers-hashicorp>=3.7.0` in docker-compose.yml. This is already configured.

## Environment URLs

After startup, access these services:

| Service | URL | Credentials |
|---------|-----|-------------|
| Airflow Web UI | http://localhost:8080 | airflow / airflow123 |
| Vault UI | http://localhost:8200 | Token: dev-root-token |
| MailHog UI | http://localhost:8025 | None |
| PostgreSQL | localhost:5432 | airflow / airflow |
| DuckDB (PostgreSQL) | localhost:15432 | superuser / duckdb |
| DuckDB (MySQL) | localhost:13306 | superuser / duckdb |

## Production Considerations

⚠️ **This setup is for local development only!**

For production, you would need to:
- Use Vault in production mode with persistent storage
- Enable Vault authentication (not dev root token)
- Use proper secrets management (not terraform.tfvars)
- Enable TLS/SSL
- Implement proper backup strategies
- Use environment-specific configurations

## Files Modified for Auto-Loading

The following files were updated to support automatic Vault secret loading:

- `infrastructure/opentofu/modules/vault/main.tf` - Added OpenWeather API key resource
- `infrastructure/opentofu/modules/vault/variables.tf` - Added openweather_api_key variable
- `infrastructure/opentofu/main.tf` - Pass API key to Vault module
- `infrastructure/docker/docker-compose.yml` - Vault secrets backend configuration
- `infrastructure/docker/.env.example` - Documentation and examples

## Summary

**Complete Fresh Start**:
```bash
cd infrastructure/docker && docker compose down -v
cd ../opentofu && tofu apply
# Enable Vault backend in .env, then:
cd ../docker && docker compose restart
```

**Quick Restart (Preserves Data)**:
```bash
cd infrastructure/docker && docker compose restart
```

**Restart with Vault Secrets Reload**:
```bash
cd infrastructure/docker && docker compose down
cd ../opentofu && tofu apply
```
