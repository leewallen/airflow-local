# OpenTofu Modules

This directory contains reusable modules for deploying and configuring Airflow locally with Docker Compose.

## Module Structure

```
modules/
├── docker/      # Docker Compose infrastructure management
├── vault/       # Vault secret management
├── database/    # Database initialization
└── airflow/     # Airflow configuration (variables & connections)
```

## Modules Overview

### Docker Module (`docker/`)

Manages Docker Compose infrastructure including:
- Creating `.env` file with environment variables
- Starting Docker Compose services
- Waiting for services to be healthy
- Cleanup on destroy

**Inputs:**
- `docker_dir` - Path to docker directory
- `project_root` - Path to project root
- `env_vars` - Map of environment variables

**Outputs:**
- `env_file_path` - Path to generated .env file
- `services_ready` - Dependency marker for service health

### Vault Module (`vault/`)

Manages HashiCorp Vault for secret storage:
- Waits for Vault to be ready
- Stores Gmail OAuth2 credentials (if configured)

**Inputs:**
- `vault_address` - Vault server address
- `vault_token` - Vault authentication token
- `email_provider` - Email provider (mailhog or gmail)
- `gmail_oauth2_*` - Gmail OAuth2 credentials
- `docker_compose_ready` - Dependency on Docker services

**Outputs:**
- `vault_ready` - Dependency marker for Vault readiness
- `gmail_secret_path` - Path to Gmail secret in Vault

### Database Module (`database/`)

Manages database initialization:
- Runs database migration scripts
- Creates required tables

**Inputs:**
- `project_root` - Path to project root
- `services_ready` - Dependency on services being ready

**Outputs:**
- `database_initialized` - Dependency marker for database initialization

### Airflow Module (`airflow/`)

Manages all Airflow configuration:
- Sets Airflow variables (API keys, units, recipients)
- Creates Airflow connections (OpenWeather API, DuckDB, SMTP, Slack)

**Inputs:**
- `database_initialized` - Dependency on database
- `openweather_api_key` - OpenWeatherMap API key
- `temperature_unit` - Temperature display unit
- `wind_speed_unit` - Wind speed display unit
- `alert_recipients` - Alert email addresses
- `report_recipients` - Report email addresses
- `slack_webhook_url` - Slack webhook URL
- `duckdb_password` - DuckDB password

**Outputs:**
- `airflow_configured` - Dependency marker for Airflow variables
- `smtp_configured` - Dependency marker for SMTP connection
- `slack_configured` - Dependency marker for Slack connection

## Module Dependencies

```
docker
  ├── vault (depends on docker.services_ready)
  └── database (depends on docker.services_ready)
      └── airflow (depends on database.database_initialized)
```

## Usage

The main configuration (`main.tf` in parent directory) orchestrates these modules:

```hcl
module "docker" {
  source = "./modules/docker"
  # ... inputs
}

module "vault" {
  source = "./modules/vault"
  docker_compose_ready = module.docker.services_ready
  # ... inputs
}

module "database" {
  source = "./modules/database"
  services_ready = module.docker.services_ready
  # ... inputs
}

module "airflow" {
  source = "./modules/airflow"
  database_initialized = module.database.database_initialized
  # ... inputs
}
```

## Benefits of Modular Structure

1. **Separation of Concerns**: Each module has a single, well-defined responsibility
2. **Reusability**: Modules can be reused in different environments
3. **Maintainability**: Easier to understand, test, and modify individual components
4. **Dependency Management**: Clear dependency chain between modules
5. **Testing**: Each module can be tested independently
