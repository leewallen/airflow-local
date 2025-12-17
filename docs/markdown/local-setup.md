# Local Setup Guide

This guide walks you through setting up the airflow-local project for local development on your macOS machine.

## Prerequisites

### Required Software

- **macOS** (Intel or Apple Silicon)
- **Docker Desktop** 4.0+
  - Download from https://www.docker.com/products/docker-desktop
  - Includes Docker and Docker Compose
- **Python** 3.9+ (for virtual environment)
  - Check: `python3 --version`
- **PostgreSQL Client** (psql)
  - Usually included with Docker Desktop
  - Verify: `psql --version`
- **Git** (optional, but recommended)

### External Accounts

- **OpenWeatherMap API Key**
  - Sign up at https://openweathermap.org/api
  - Get a free API key

## Step 1: Clone or Download Project

```bash
# Clone the repository
git clone <your-repo-url> airflow-local
cd airflow-local

# Or download and extract the zip file
unzip airflow-local.zip
cd airflow-local
```

## Step 2: Run Bootstrap Script

The bootstrap script sets up your development environment:

```bash
bash scripts/bootstrap.sh
```

This script will:
1. Check Python version (requires 3.9+)
2. Create a Python virtual environment
3. Install dependencies from requirements.txt
4. Check Docker installation
5. Create `.env` file from template
6. Provide next steps

### Expected Output

```
===========================================
Airflow Local - Bootstrap Setup
===========================================

Found Python 3.11.6
Creating Python virtual environment...
Virtual environment created at /path/to/venv
Activating virtual environment...
Upgrading pip, setuptools, and wheel...
Installing project dependencies...
Checking Docker installation...
✓ Docker is installed
Checking Docker Compose installation...
✓ Docker Compose is installed

===========================================
✓ Bootstrap completed successfully!
===========================================

Next steps:
1. Edit infrastructure/docker/.env with your settings
2. Run: `docker compose -f infrastructure/docker/docker-compose.yml up -d`
3. Wait for services to be healthy
4. Run: bash scripts/init-db.sh
```

## Step 3: Configure Environment Variables

Edit the `.env` file created by bootstrap:

```bash
nano infrastructure/docker/.env
```

Key variables to set:

### AIRFLOW_UID

This should be your local user ID. Get it with:

```bash
id -u
```

Set it in `.env`:

```bash
AIRFLOW_UID=501  # Replace with your actual UID
```

### Airflow Web Credentials

```bash
_AIRFLOW_WWW_USER_USERNAME=airflow
_AIRFLOW_WWW_USER_PASSWORD=removed  # Change in production!
```

### OpenWeatherMap API Key

Add your API key:

```bash
# Note: This is optional if you don't plan to run the weather DAG initially
OPENWEATHER_API_KEY=your-actual-api-key-here
```

### Example `.env` file

```bash
# Airflow UID - use your local user ID for file permissions
AIRFLOW_UID=501

# Airflow Web UI credentials
_AIRFLOW_WWW_USER_USERNAME=airflow
_AIRFLOW_WWW_USER_PASSWORD=removed

# OpenWeatherMap API Key (optional for initial setup)
OPENWEATHER_API_KEY=your-api-key-here

# Additional Python packages to install
_PIP_ADDITIONAL_REQUIREMENTS=duckdb
```

## Step 4: Start Docker Services

Navigate to the infrastructure/docker directory:

```bash
cd infrastructure/docker
```

Start all services:

```bash
docker compose up -d
```

Monitor startup:

```bash
docker compose logs -f
```

Services will be healthy when you see:
- PostgreSQL: "database system is ready to accept connections"
- Redis: "Ready to accept connections"
- DuckDB: "Server started"
- Airflow: All services reporting healthy

This typically takes 1-2 minutes. Press `Ctrl+C` when done.

### Expected Services

```bash
docker ps

CONTAINER ID   IMAGE                         STATUS
abc123...      postgres:13                   Up 2 minutes (healthy)
def456...      redis:7.2                    Up 2 minutes (healthy)
ghi789...      apecloud/myduckserver:latest Up 2 minutes (healthy)
jkl012...      apache/airflow:2.7.3          Up 1 minute (healthy)
```

## Step 5: Initialize Database

Run the database initialization script:

```bash
cd /path/to/airflow-local  # Back to project root
bash scripts/init-db.sh
```

This script will:
1. Check DuckDB is running
2. Wait for DuckDB to be healthy
3. Execute all SQL migrations
4. Verify table creation

### Expected Output

```
===========================================
Initializing DuckDB Database
===========================================

Checking if DuckDB container is running...
✓ DuckDB container is running
Waiting for DuckDB to be healthy...
✓ DuckDB is ready
Running database migrations...
Applying: 001_create_weather_observations.sql
  ✓ Applied successfully

===========================================
✓ Database initialization completed!
===========================================
```

## Step 6: Verify Setup

Run the verification script:

```bash
bash scripts/verify-setup.sh
```

This checks:
- All Docker containers are running
- Database connectivity
- Airflow configuration
- DAG loading
- Table existence

### Expected Output

```
===========================================
Verifying Airflow Local Setup
===========================================

1. Docker Services:
Checking PostgreSQL... ✓
Checking Redis... ✓
Checking DuckDB... ✓
Checking Airflow Webserver... ✓
Checking Airflow Scheduler... ✓
Checking Airflow Worker... ✓

2. Database Connectivity:
Checking PostgreSQL accessibility... ✓
Checking DuckDB accessibility... ✓

3. Airflow Configuration:
Checking Airflow webserver health... ✓
Checking DuckDB connection exists... ✓
Checking OpenWeatherMap connection exists... ✓
Checking Weather DAG loaded... ✓

4. Database Schema:
Checking weather_observations table exists... ✓

===========================================
Results: 10 passed, 0 failed
===========================================
✓ All checks passed!
```

## Step 7: Access Airflow UI

Open your browser and navigate to:

```
http://localhost:8080
```

**Default credentials**:
- Username: `airflow`
- Password: `airflow` (or whatever you set in .env)

### What You Should See

1. **DAGs page** - Shows `fetch_weather_data` DAG
2. **Admin > Connections** - Shows `openweather_api` and `duckdb_connection`
3. **Admin > Variables** - Shows `openweather_api_key` (if set)

## Step 8: (Optional) Enable and Run Weather DAG

To run the weather data pipeline:

### Option A: Enable and Wait for Schedule

1. Go to DAGs page
2. Click "fetch_weather_data"
3. Toggle "On" in the DAG details
4. DAG will run according to schedule (every 4 hours)

### Option B: Trigger Manually

1. Go to DAGs page
2. Click "fetch_weather_data"
3. Click "Trigger DAG" button
4. Watch task execution in the UI

### Monitor Execution

In Airflow UI:
1. Click on the DAG run
2. View task status
3. Click on task to see logs
4. Check "Graph View" to see task dependencies

## Step 9: Query Data in DuckDB

Once the DAG has run and inserted data, query it:

```bash
# Connect to DuckDB
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck

# List tables
\dt

# Count observations
SELECT COUNT(*) as total_observations FROM weather_observations;

# View recent data
SELECT
    observation_id,
    location,
    observation_time,
    temperature,
    humidity,
    weather_condition
FROM weather_observations
ORDER BY created_at DESC
LIMIT 5;

# Exit
\q
```

## Troubleshooting

### Docker container not starting

**Problem**: `ERROR: no container with name 'docker-xxx-1'`

**Solution**:
```bash
# Check what containers exist
docker ps -a

# Restart docker-compose
cd infrastructure/docker
docker compose restart
```

### DuckDB connection refused

**Problem**: `psql: error: FATAL: could not connect to server`

**Solution**:
```bash
# Check DuckDB is running
docker ps | grep duckdb

# Check DuckDB logs
docker logs docker-duckdb-1

# Restart DuckDB
docker compose -f infrastructure/docker/docker-compose.yml restart duckdb

# Wait for health check and retry
```

### Airflow DAG not appearing

**Problem**: `fetch_weather_data` DAG doesn't show in Airflow UI

**Solution**:
```bash
# Wait 60 seconds for Airflow to parse DAGs
sleep 60

# Force DAG parsing
docker exec docker-airflow-webserver-1 airflow dags list

# Check for syntax errors
python -m py_compile dags/example_01/weather_dag.py
```

### Permission denied on scripts

**Problem**: `bash: ./scripts/bootstrap.sh: Permission denied`

**Solution**:
```bash
chmod +x scripts/*.sh
bash scripts/bootstrap.sh
```

### Port already in use

**Problem**: `bind: address already in use`

**Solution**:
```bash
# Find what's using the port (e.g., 8080)
lsof -i :8080

# Kill the process
kill -9 <PID>

# Or change port in docker-compose.yml
```

## Common Commands

### Start/Stop Services

```bash
# Start all services
cd infrastructure/docker && docker compose up -d

# Stop services
docker compose down

# Stop and remove volumes (cleans data)
docker compose down -v

# View logs
docker compose logs -f

# Restart specific service
docker compose restart airflow-webserver
```

### Airflow CLI

```bash
# List DAGs
docker exec docker-airflow-webserver-1 airflow dags list

# Get DAG status
docker exec docker-airflow-webserver-1 airflow dags show fetch_weather_data

# List variables
docker exec docker-airflow-webserver-1 airflow variables list

# Get variable value
docker exec docker-airflow-webserver-1 airflow variables get openweather_api_key

# List connections
docker exec docker-airflow-webserver-1 airflow connections list

# Get connection
docker exec docker-airflow-webserver-1 airflow connections get duckdb_connection
```

### DuckDB Queries

```bash
# Connect to DuckDB
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck

# Common queries
\dt                                    # List tables
\d weather_observations               # Show table schema
SELECT COUNT(*) FROM weather_observations;  # Count rows
\q                                    # Exit
```

### Database Migrations

```bash
# Run migrations
bash scripts/init-db.sh

# View migration files
ls -la infrastructure/migrations/
```

## Development Workflow

### Creating a New DAG

1. Create file: `dags/your_dag_name.py`
2. Define DAG with tasks
3. Airflow auto-discovers within 60 seconds
4. Test via Airflow UI

### Running Tests

```bash
# Activate virtual environment
source venv/bin/activate

# Run all tests
pytest

# Run specific test
pytest tests/unit/dags/test_weather_dag.py -v

# Run with coverage
pytest --cov=dags tests/
```

### Adding Dependencies

```bash
# Add to requirements.txt
echo "new-package==1.0.0" >> requirements.txt

# Reinstall
pip install -r requirements.txt
```

## Cleanup

To completely reset your environment:

```bash
bash scripts/cleanup.sh
```

This will:
1. Stop all Docker containers
2. Optionally remove volumes (clears data)
3. Clean up temporary files

To remove virtual environment:

```bash
rm -rf venv
```

## Next Steps

- Read [Architecture Documentation](architecture.md) to understand system design
- Explore the example DAG: `dags/example_01/weather_dag.py`
- Create your first DAG in the `dags/` directory
- Write tests in `tests/` directory
- Check [Troubleshooting Guide](troubleshooting.md) if issues arise

## Getting Help

- Airflow docs: https://airflow.apache.org/docs/
- DuckDB docs: https://duckdb.org/docs/
- Docker docs: https://docs.docker.com/
- Project issues: Check GitHub repository

## Additional Resources

- [Example 01: Weather API Pipeline](examples/example-01-weather-api.md)
- [DuckDB Guide](duckdb-guide.md)
- [Troubleshooting Guide](troubleshooting.md)
- [Deployment Guide](deployment.md)
