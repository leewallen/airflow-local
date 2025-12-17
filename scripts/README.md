# Utility Scripts

This directory contains helper scripts for managing the Airflow local development environment.

## Quick Start

### Full Deployment (Recommended)

Deploy everything with a single command:

```bash
bash scripts/deploy.sh
```

This script:
1. ✓ Checks prerequisites (Docker, Python)
2. ✓ Sets up Python virtual environment
3. ✓ Creates `.env` file if needed
4. ✓ Starts all Docker services
5. ✓ Waits for services to be healthy
6. ✓ Initializes the database
7. ✓ Verifies the complete setup
8. ✓ Shows access information

### Full Teardown (Cleanup Everything)

Remove everything:

```bash
bash scripts/teardown.sh
```

This script:
1. ✓ Stops all Docker containers
2. ✓ Removes volumes (optional - preserves data if declined)
3. ✓ Cleans up temporary files
4. ✓ Optionally removes Python virtual environment
5. ✓ Optionally resets `.env` file

## Individual Scripts

### bootstrap.sh

**Purpose**: Initial setup of Python virtual environment

**When to use**: First time setup or resetting Python environment

**What it does**:
- Checks Python version (requires 3.9+)
- Creates virtual environment
- Installs dependencies
- Creates `.env` file from template
- Checks Docker installation

**Usage**:
```bash
bash scripts/bootstrap.sh
```

### deploy.sh

**Purpose**: Complete deployment and configuration

**When to use**: Full setup from scratch or after major changes

**What it does**:
- Runs bootstrap if needed
- Checks/creates `.env` file
- Starts Docker Compose services
- Waits for all services to be healthy
- Initializes database and runs migrations
- Verifies complete setup
- Shows next steps and access information

**Usage**:
```bash
bash scripts/deploy.sh
```

**Features**:
- Interactive prompts for configuration
- Color-coded output for easy reading
- Detailed progress reporting
- Automatic health checks
- Clear next steps at the end

### init-db.sh

**Purpose**: Initialize database and run migrations

**When to use**: After Docker services are running, or to re-apply migrations

**What it does**:
- Checks if DuckDB is running
- Waits for DuckDB to be healthy
- Applies all migrations from `infrastructure/migrations/`
- Creates tables and indexes
- Verifies migration success

**Usage**:
```bash
bash scripts/init-db.sh
```

### verify-setup.sh

**Purpose**: Verify all services and configuration are working

**When to use**: After deployment or to diagnose issues

**What it checks**:
1. All Docker containers are running
2. PostgreSQL connectivity
3. DuckDB connectivity
4. Airflow webserver health
5. Airflow connections (DuckDB, OpenWeatherMap)
6. DAG is loaded
7. Database schema exists

**Usage**:
```bash
bash scripts/verify-setup.sh
```

**Output**: Summary of passed/failed checks

### teardown.sh

**Purpose**: Stop and remove all services and data

**When to use**: Clean shutdown or complete reset

**What it does**:
1. Stops Docker containers
2. Removes containers and optionally volumes
3. Cleans up temporary files
4. Optionally removes virtual environment
5. Optionally resets `.env` file

**Usage**:
```bash
bash scripts/teardown.sh
```

**Prompts** (interactive):
- Confirm teardown
- Keep or remove volumes (data)
- Keep or remove virtual environment
- Keep or reset `.env` file

### cleanup.sh

**Purpose**: Simple cleanup of Docker services

**When to use**: Quick cleanup without interactive prompts

**What it does**:
- Stops and removes Docker containers
- Prompts to remove volumes
- Cleans up temporary files

**Usage**:
```bash
bash scripts/cleanup.sh
```

### weather_aggregate_report.sh

**Purpose**: Generate 14-day weather aggregate report in markdown format

**When to use**: Generate reports of weather statistics or analyze historical trends

**What it does**:
- Queries the past 14 days of weather observations from DuckDB
- Calculates aggregate statistics (averages, min/max, totals)
- Displays temperatures in Fahrenheit and Celsius
- Displays wind speeds in mph and km/h
- Optionally includes location breakdown
- Optionally includes weather condition analysis
- Auto-detects database location or Docker container

**Usage**:
```bash
# Basic usage
bash scripts/weather_aggregate_report.sh

# With all options
bash scripts/weather_aggregate_report.sh --location --conditions --verbose

# Specify database path
bash scripts/weather_aggregate_report.sh -d /path/to/airflow.duckdb

# Show help
bash scripts/weather_aggregate_report.sh --help
```

**Options**:
- `-h, --help` - Display help message
- `-d, --db PATH` - Path to DuckDB database file
- `-l, --location` - Include per-location breakdown
- `-c, --conditions` - Include weather condition analysis
- `-v, --verbose` - Show SQL queries being executed

**Output Example**:
```markdown
# Weather Observations Report - Last 14 Days

## Summary Statistics

| Metric | Value |
|--------|-------|
| Total Observations | 84 |
| Date Range | 2024-12-01T00:00:00 to 2024-12-15T23:00:00 |
| Average Temperature | 52.3°F (11.3°C) |
| Average Wind Speed | 8.4 mph (13.5 km/h) |
| Total Rain | 12.5 mm |
| Total Snow | 0.0 mm |
```

## Usage Workflows

### Complete Setup From Scratch

```bash
# One command does everything
bash scripts/deploy.sh
```

### Setup and Access Airflow

```bash
# Deploy everything
bash scripts/deploy.sh

# Access Airflow UI
open http://localhost:8080

# Or enable and run the DAG:
# 1. Go to http://localhost:8080/dags/fetch_weather_data
# 2. Toggle "On" to enable
# 3. Or click "Trigger DAG"
```

### Setup, Run, and Teardown

```bash
# Start everything
bash scripts/deploy.sh

# ... do some work ...

# Stop everything
bash scripts/teardown.sh
```

### Redeploy After Code Changes

```bash
# Stop services
bash scripts/teardown.sh

# Deploy again with updated code
bash scripts/deploy.sh
```

### Check Current Status

```bash
# Verify everything is working
bash scripts/verify-setup.sh

# View current Docker status
docker-compose -f infrastructure/docker/docker-compose.yml ps

# View logs
docker-compose -f infrastructure/docker/docker-compose.yml logs -f
```

### Access Databases

```bash
# Connect to DuckDB
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck

# Connect to PostgreSQL (Airflow metadata)
PGPASSWORD=airflow psql -h localhost -p 5432 -U airflow -d airflow
```

### Generate Weather Reports

```bash
# Generate basic weather report
bash scripts/weather_aggregate_report.sh

# Generate detailed report with locations and conditions
bash scripts/weather_aggregate_report.sh --location --conditions

# Generate report and save to file
bash scripts/weather_aggregate_report.sh > weather_report.md

# Generate report with all details and save
bash scripts/weather_aggregate_report.sh -l -c > detailed_weather_report.md
```

## Script Features

### Error Handling
- All scripts check prerequisites
- Proper error messages on failure
- Exit codes for automation

### User Interaction
- `deploy.sh`: Interactive (prompts for .env confirmation)
- `teardown.sh`: Interactive (confirms destructive actions)
- Others: Non-interactive (suitable for automation)

### Output
- Color-coded messages (green for success, red for error, yellow for warnings)
- Progress indicators
- Detailed status information
- Clear next steps

### Logging
- All operations logged with clear messages
- Errors shown with context
- Suggestions for fixing issues

## Troubleshooting

### Script fails to run

```bash
# Make scripts executable
chmod +x scripts/*.sh

# Then run
bash scripts/deploy.sh
```

### Port already in use

```bash
# Find what's using the port (e.g., 8080)
lsof -i :8080

# Kill the process
kill -9 <PID>

# Or change port in infrastructure/docker/docker-compose.yml
```

### Services won't start

```bash
# Check logs
docker-compose -f infrastructure/docker/docker-compose.yml logs

# Restart services
docker-compose -f infrastructure/docker/docker-compose.yml restart

# If still failing, reset everything
bash scripts/teardown.sh
bash scripts/deploy.sh
```

### Database issues

```bash
# Reinitialize database
bash scripts/init-db.sh

# Or reset everything and redeploy
bash scripts/teardown.sh
bash scripts/deploy.sh
```

## Advanced Usage

### Automated Deployment (No Prompts)

For CI/CD or automated deployment:

```bash
#!/bin/bash
set -e

# Setup .env before running
export AIRFLOW_UID=$(id -u)
export OPENWEATHER_API_KEY="your-api-key"

# Run deploy (will create .env if needed)
bash scripts/deploy.sh < /dev/null  # Provides default answers
```

### Custom Configuration

Before running scripts, set environment variables:

```bash
# Set custom Airflow password
export _AIRFLOW_WWW_USER_PASSWORD="your-password"

# Set API key
export OPENWEATHER_API_KEY="your-api-key"

# Run deploy
bash scripts/deploy.sh
```

### Running Individual Checks

```bash
# Just verify setup without deploying
bash scripts/verify-setup.sh

# Just initialize database (assumes services running)
bash scripts/init-db.sh

# Just bootstrap Python env
bash scripts/bootstrap.sh
```

## Exit Codes

All scripts use standard exit codes:

- `0` - Success
- `1` - Error (check error message)
- Other - Specific error condition

This allows scripts to be used in automation:

```bash
if bash scripts/verify-setup.sh; then
    echo "Setup is complete and healthy"
else
    echo "Setup failed, see errors above"
    exit 1
fi
```

## Notes

- Scripts should be run from project root: `bash scripts/script-name.sh`
- All scripts check prerequisites before running
- Destructive operations (teardown) prompt for confirmation
- Scripts use relative paths, so directory doesn't matter
- Scripts are idempotent where possible (safe to run multiple times)

## See Also

- [Local Setup Guide](../docs/local-setup.md) - Step-by-step setup
- [Architecture Documentation](../docs/architecture.md) - System design
- [Troubleshooting Guide](../docs/troubleshooting.md) - Fix common issues
