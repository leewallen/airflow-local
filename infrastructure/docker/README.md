# Airflow Docker Infrastructure

This directory contains the Docker Compose configuration for running Apache Airflow locally on macOS with Apple Silicon (M1/M2).

## Architecture

The docker-compose.yml file defines all services needed for a complete Airflow development environment:

### Core Airflow Components
- **airflow-webserver**: Web UI for monitoring and managing DAGs
- **airflow-scheduler**: Schedules and triggers DAG runs
- **airflow-worker**: Executes tasks using CeleryExecutor
- **airflow-triggerer**: Handles deferred tasks
- **airflow-init**: One-time initialization and database migration

### Supporting Services
- **PostgreSQL**: Metadata database for Airflow
- **Redis**: Message broker for Celery
- **DuckDB**: Analytical database for data processing
- **MailHog**: Email testing tool
- **HashiCorp Vault**: Secrets management

## Setup Instructions

### 1. Environment Configuration

Copy the example environment file and configure your settings:

```bash
cp .env.example .env
```

**Important**: Generate a Fernet key for encrypting secrets:

```bash
python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"
```

Add the generated key to your `.env` file:

```env
AIRFLOW__CORE__FERNET_KEY=your-generated-key-here
```

### 2. Start Services

Start all services:

```bash
docker compose up -d
```

Start with debug CLI enabled:

```bash
docker compose --profile debug up -d
```

### 3. Access Services

- **Airflow Web UI**: http://localhost:8080
  - Username: `airflow` (default)
  - Password: `airflow` (default)
- **MailHog UI**: http://localhost:8025
- **Vault UI**: http://localhost:8200
  - Token: `dev-root-token` (default)
- **PostgreSQL**: `localhost:5432`
- **DuckDB (PostgreSQL protocol)**: `localhost:15432`
- **DuckDB (MySQL protocol)**: `localhost:13306`

### 4. Monitor Services

Check service status:

```bash
docker compose ps
```

View logs:

```bash
# All services
docker compose logs -f

# Specific service
docker compose logs -f airflow-webserver
```

### 5. Stop Services

```bash
docker compose down
```

Remove volumes (WARNING: deletes all data):

```bash
docker compose down -v
```

## Services Details

| Service | Image | Port(s) | Purpose |
|---------|-------|---------|---------|
| airflow-webserver | apache/airflow:2.10.4 | 8080 | Web UI |
| airflow-scheduler | apache/airflow:2.10.4 | - | Task scheduling |
| airflow-worker | apache/airflow:2.10.4 | - | Task execution |
| airflow-triggerer | apache/airflow:2.10.4 | - | Deferred tasks |
| postgres | postgres:16-alpine | 5432 | Metadata DB |
| redis | redis:7.4-alpine | 6379 | Message broker |
| duckdb | apecloud/myduckserver:latest | 15432, 13306 | Analytics DB |
| mailhog | mailhog/mailhog:v1.0.1 | 1025, 8025 | Email testing |
| vault | hashicorp/vault:1.18 | 8200 | Secrets mgmt |

## Refactoring Improvements

The docker-compose.yml has been refactored with the following improvements:

### Security Enhancements
- ✅ Removed hardcoded credentials
- ✅ Environment variables for all secrets
- ✅ Proper Fernet key configuration
- ✅ Externalized configuration via `.env` file
- ✅ airflow-init minimizes root operations (directory setup only), then switches to airflow user via entrypoint

### Modernization
- ✅ Removed deprecated `version` field
- ✅ Updated to Airflow 2.10.4
- ✅ Updated PostgreSQL to v16
- ✅ Updated Redis to v7.4
- ✅ Updated Vault to v1.18
- ✅ Alpine-based images for smaller footprint

### Organization
- ✅ Clear section headers and comments
- ✅ Logical service grouping
- ✅ Consistent container naming
- ✅ Standardized healthcheck configuration
- ✅ Changed `restart: always` to `restart: unless-stopped`

### Performance
- ✅ Resource limits (CPU/memory) for all services
- ✅ Dedicated bridge network (`airflow-network`)
- ✅ Optimized healthcheck intervals
- ✅ Named volumes for better management

## Resource Limits

Default resource allocations per service:

| Service | CPU Limit | Memory Limit | CPU Reserve | Memory Reserve |
|---------|-----------|--------------|-------------|----------------|
| Airflow Services | 2.0 | 2G | 0.5 | 512M |
| PostgreSQL | 1.0 | 1G | 0.25 | 256M |
| Redis | 0.5 | 512M | 0.1 | 128M |
| DuckDB | 1.0 | 1G | 0.25 | 256M |
| Vault | 0.5 | 512M | 0.1 | 128M |
| MailHog | 0.25 | 256M | 0.1 | 64M |

## Using DuckDB in Airflow DAGs

DuckDB is available via PostgreSQL wire protocol:

```python
from airflow.providers.postgres.hooks.postgres import PostgresHook

# Create connection in Airflow UI or add to connections
# Host: duckdb
# Port: 5432
# Login: (superuser)
# Password: (as configured in DUCKDB_SUPERUSER_PASSWORD)

hook = PostgresHook(postgres_conn_id='duckdb_connection')
result = hook.get_records("SELECT * FROM your_table")
```

## Using Vault for Secrets Management

HashiCorp Vault is configured for secrets management with programmatic access from DAGs.

### Starting the System with Vault

⚠️ **Important**: Use the `restart-airflow.sh` script (located in the project root) to start the system properly. This script:

1. Starts Vault in a separate container
2. Loads secrets and connections into Vault
3. Starts Airflow with standard Apache images
4. Installs the Vault provider at runtime in all containers

```bash
# From project root directory
./restart-airflow.sh
```

**Note**: The Vault provider is installed at RUNTIME (not baked into the image) and will be LOST on container restart. Always use `restart-airflow.sh` after `docker compose down`.

### Why Not Use Airflow's Vault Secrets Backend?

Airflow's native Vault secrets backend integration (`AIRFLOW__SECRETS__BACKEND`) is **NOT enabled** in this setup because:
- It's unreliable with runtime package installation (`_PIP_ADDITIONAL_REQUIREMENTS`)
- The provider must be pre-installed in the image for secrets backend to work correctly
- Using standard Apache Airflow images was a design requirement

Instead, access Vault secrets **programmatically** from your DAG code (see examples below).

### How It Works

Secrets are stored in Vault at:
- Variables: `secret/data/variables/<variable_key>`
- Connections: `secret/data/connections/<connection_id>`
- Vault address: `http://vault:8200`
- Dev root token: `dev-root-token`

### Storing Secrets in Vault

#### Option 1: Using the Vault UI

1. Open http://localhost:8200
2. Log in with token: `dev-root-token`
3. Navigate to `secret/` (KV v2 engine)
4. Create secrets:
   - For connections: `secret/connections/<connection_id>`
   - For variables: `secret/variables/<variable_key>`

#### Option 2: Using Vault CLI

```bash
# Set Vault address and token
export VAULT_ADDR='http://localhost:8200'
export VAULT_TOKEN='dev-root-token'

# Store a connection (as JSON)
vault kv put secret/connections/my_postgres_conn \
  conn_type=postgres \
  host=postgres \
  login=airflow \
  password=airflow \
  port=5432 \
  schema=airflow

# Store a variable
vault kv put secret/variables/my_api_key value="secret-api-key-123"
```

#### Option 3: Using Docker Exec

```bash
# Store a connection
docker exec airflow-vault vault kv put secret/connections/my_postgres_conn \
  conn_type=postgres \
  host=postgres \
  login=airflow \
  password=airflow \
  port=5432

# Store a variable
docker exec airflow-vault vault kv put secret/variables/my_variable \
  value="my-secret-value"
```

### Using Secrets in DAGs

Since Vault secrets backend integration is NOT enabled, you must access Vault secrets **programmatically** from your DAG code.

#### Option 1: Using VaultHook (Recommended)

```python
from airflow import DAG
from airflow.providers.hashicorp.hooks.vault import VaultHook
from airflow.decorators import task

@task
def get_secret_from_vault():
    # Create Vault hook
    hook = VaultHook(vault_conn_id='vault_default')

    # Get a variable
    secret_data = hook.get_secret('secret/variables/my_api_key')
    api_key = secret_data['data']['data']['value']

    # Get a connection
    conn_data = hook.get_secret('secret/connections/my_postgres_conn')
    host = conn_data['data']['data']['host']

    return api_key

with DAG('vault_example', ...) as dag:
    get_secret_from_vault()
```

#### Option 2: Using hvac Library Directly

```python
from airflow import DAG
from airflow.decorators import task
import hvac

@task
def access_vault_directly():
    # Create Vault client
    client = hvac.Client(
        url='http://vault:8200',
        token='dev-root-token'
    )

    # Get a variable
    secret = client.secrets.kv.v2.read_secret_version(
        path='variables/my_api_key'
    )
    api_key = secret['data']['data']['value']

    # Get a connection
    conn = client.secrets.kv.v2.read_secret_version(
        path='connections/my_postgres_conn'
    )
    db_host = conn['data']['data']['host']

    return api_key

with DAG('hvac_example', ...) as dag:
    access_vault_directly()
```

### Storing API Keys (Example: OpenWeather)

For API keys like OpenWeather, store them as variables in Vault:

```bash
# Store the API key
docker exec -e VAULT_TOKEN=dev-root-token airflow-vault \
  vault kv put secret/variables/openweather_api_key \
  value="your-api-key-here"

# Verify it's stored
docker exec -e VAULT_TOKEN=dev-root-token airflow-vault \
  vault kv get secret/variables/openweather_api_key
```

Then use it in your DAG:

```python
from airflow.models import Variable

# Automatically retrieved from Vault
api_key = Variable.get("openweather_api_key")
```

### Disabling Vault Secrets Backend

If you want to disable Vault and use the database for secrets:

1. Remove or comment out the Vault configuration in your `.env` file
2. Restart services:
```bash
docker compose restart
```

### Vault Secret Paths

The default configuration uses these paths in Vault:

| Type | Path Pattern | Example |
|------|-------------|---------|
| Connections | `secret/data/connections/<conn_id>` | `secret/data/connections/postgres_default` |
| Variables | `secret/data/variables/<var_key>` | `secret/data/variables/api_key` |

**Note**: Vault KV v2 automatically adds `/data/` to the path when reading secrets.

## Troubleshooting

### Permission Issues

If you encounter permission errors with DAGs or logs:

```bash
# Set the correct AIRFLOW_UID
echo "AIRFLOW_UID=$(id -u)" >> .env
docker compose down
docker compose up -d
```

### Database Migration Issues

If database migrations fail:

```bash
docker compose down -v
docker compose up -d
```

### Service Health Checks Failing

View detailed logs for the failing service:

```bash
docker compose logs -f <service-name>
```

### Network Issues

Recreate the network:

```bash
docker compose down
docker network rm airflow-network
docker compose up -d
```

### Port Conflicts

Check if ports are already in use:

```bash
# Check specific port
lsof -i :8080

# Kill process using port
kill -9 <PID>
```

## Development Workflow

1. Place your DAGs in `../../dags/` directory
2. DAGs will be automatically synced to the Airflow containers
3. Airflow will detect new/modified DAGs automatically
4. Monitor DAG execution in the web UI

## Clean Up

Remove all resources:

```bash
# Stop services and remove containers
docker compose down

# Remove named volumes
docker volume rm airflow-postgres-db airflow-logs airflow-plugins airflow-config airflow-duckdb-data

# Remove network
docker network rm airflow-network
```

## Additional Resources

- [Apache Airflow Documentation](https://airflow.apache.org/docs/)
- [DuckDB Documentation](https://duckdb.org/docs/)
- [Docker Compose Documentation](https://docs.docker.com/compose/)
- [MailHog Documentation](https://github.com/mailhog/MailHog)
- [HashiCorp Vault Documentation](https://www.vaultproject.io/docs)
