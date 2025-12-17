# Complete System Restart Guide

This guide shows you how to restart the entire Airflow system and automatically load the OpenWeather API key into Vault.

## Quick Method: Using OpenTofu (Recommended)

This method automatically:
- Starts all Docker services
- Loads the OpenWeather API key into Vault
- Configures everything for you

### Step 1: Stop Everything

```bash
cd infrastructure/docker
docker compose down
```

### Step 2: Start with OpenTofu

```bash
cd ../opentofu
tofu apply -auto-approve
```

This will:
1. ✅ Start all Docker services (Airflow, Vault, PostgreSQL, etc.)
2. ✅ Wait for Vault to be ready
3. ✅ **Automatically store your OpenWeather API key in Vault** at `secret/variables/openweather_api_key`
4. ✅ Initialize Airflow database
5. ✅ Create admin user

### Step 3: Verify Vault Has the API Key

```bash
docker exec -e VAULT_TOKEN=dev-root-token airflow-vault \
  vault kv get secret/variables/openweather_api_key
```

You should see:
```
==== Data ====
Key      Value
---      -----
value    YOUR_API_KEY_HERE
```

### Step 4: Use in Your DAGs

```python
from airflow.models import Variable

# Automatically retrieved from Vault!
api_key = Variable.get("openweather_api_key")
```

## Manual Method: Docker Compose + Manual Vault Setup

If you prefer to do it manually:

### Step 1: Start Services

```bash
cd infrastructure/docker
docker compose down
docker compose up -d
```

### Step 2: Wait for Services

```bash
# Wait 30-60 seconds for all services to be healthy
docker compose ps
```

### Step 3: Load API Key into Vault

```bash
docker exec -e VAULT_TOKEN=dev-root-token airflow-vault \
  vault kv put secret/variables/openweather_api_key \
  value="YOUR_API_KEY_HERE"
```

### Step 4: Verify

```bash
docker exec -e VAULT_TOKEN=dev-root-token airflow-vault \
  vault kv get secret/variables/openweather_api_key
```

## Access Your Services

| Service | URL | Credentials |
|---------|-----|-------------|
| Airflow Web UI | http://localhost:8080 | airflow / airflow123 |
| Vault UI | http://localhost:8200 | Token: dev-root-token |
| MailHog UI | http://localhost:8025 | None |

## Test the Integration

1. Go to Airflow UI: http://localhost:8080
2. Find the `test_vault_openweather` DAG
3. Trigger it manually (click the play button)
4. Check the logs - you should see:
   ```
   ✅ Successfully retrieved OpenWeather API key from Vault!
      Masked key: d92f...1b86
   ```

## Important Notes

⚠️ **Vault in Dev Mode**: Vault is running in dev mode with in-memory storage. When you run `docker compose down`, all Vault data is lost. You need to re-run Step 2 (OpenTofu) or Step 3 (manual) to restore secrets.

💡 **Preserve Data**: Use `docker compose restart` instead of `down/up` to keep Vault data intact.

## Configuration Files

The OpenWeather API key is configured in:
- **Source**: `infrastructure/opentofu/terraform.tfvars` (line 12)
- **Destination**: Vault at `secret/variables/openweather_api_key`
- **Retrieved by**: Any DAG using `Variable.get("openweather_api_key")`

## Troubleshooting

### Problem: Variable.get("openweather_api_key") returns KeyError

**Solution**: Check if Vault secrets backend is enabled in `.env`:
```bash
grep "AIRFLOW__SECRETS__BACKEND" infrastructure/docker/.env
```

If not present, add:
```env
AIRFLOW__SECRETS__BACKEND=airflow.providers.hashicorp.vault.secrets.vault.VaultBackend
AIRFLOW__SECRETS__BACKEND_KWARGS={"connections_path": "connections", "variables_path": "variables", "config_path": null, "url": "http://vault:8200", "token": "dev-root-token", "mount_point": "secret"}
```

Then restart:
```bash
cd infrastructure/docker
docker compose restart
```

### Problem: Vault is empty after restart

**Cause**: Vault runs in dev mode (in-memory storage)

**Solution**: Re-run `tofu apply` or manually load the secret again

## Summary Commands

**Complete Fresh Start (Recommended)**:
```bash
cd infrastructure/docker && docker compose down
cd ../opentofu && tofu apply -auto-approve
```

**Quick Restart (Preserves Vault Data)**:
```bash
cd infrastructure/docker && docker compose restart
```

**Manual Restart with Vault Reload**:
```bash
cd infrastructure/docker
docker compose down && docker compose up -d
sleep 30
docker exec -e VAULT_TOKEN=dev-root-token airflow-vault \
  vault kv put secret/variables/openweather_api_key value="YOUR_API_KEY_HERE"
```
