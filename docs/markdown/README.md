# Airflow Local Documentation

This directory contains comprehensive documentation for the airflow-local project.

## Quick Start

- **First time setup?** → Start with [Local Setup Guide](local-setup.md)
- **Understanding the architecture?** → Read [Architecture Documentation](architecture.md)
- **Deploying to production?** → Check [Deployment Guide](deployment.md)
- **Something not working?** → See [Troubleshooting Guide](troubleshooting.md)
- **Working with DuckDB?** → Read [DuckDB Guide](duckdb-guide.md)

## Documentation Structure

```
docs/
├── README.md                    # This file
├── architecture.md              # Architecture decisions & diagrams
├── deployment.md                # Deployment guide for all environments
├── local-setup.md               # Local development setup instructions
├── troubleshooting.md           # Common issues and solutions
├── duckdb-guide.md              # DuckDB-specific documentation
└── examples/
    └── example-01-weather-api.md # Weather API pipeline walkthrough
```

## Project Overview

**airflow-local** is a complete local development environment for Apache Airflow with DuckDB integration.

### Key Features

- 🐳 **Docker Compose** - Complete local development environment
- ✈️ **Apache Airflow** - 2.7.3 with CeleryExecutor
- 🦆 **DuckDB** - PostgreSQL-compatible data warehouse
- 🔧 **OpenTofu** - Infrastructure as Code for K3s deployment
- 📊 **Weather API** - Example DAG fetching OpenWeatherMap data
- 🧪 **Testing** - Unit and integration test structure
- 📚 **Documentation** - Comprehensive guides and examples

### Technology Stack

| Component | Technology | Version |
|-----------|-----------|---------|
| Orchestration | Apache Airflow | 2.7.3 |
| Executor | CeleryExecutor | 2.7.3 |
| Broker | Redis | 7.2 |
| Database | PostgreSQL | 13 |
| Data Warehouse | DuckDB (MyDuck) | Latest |
| Container Runtime | Docker | Latest |
| IaC | OpenTofu | 1.6+ |
| Python | Python | 3.9+ |

## Directory Structure

```
airflow-local/
├── dags/                        # Airflow DAGs
├── plugins/                     # Custom Airflow plugins
├── tests/                       # Unit & integration tests
├── scripts/                     # Utility scripts
├── docs/                        # This documentation
├── config/                      # Configuration templates
├── infrastructure/              # Infrastructure & deployment
│   ├── docker/                 # Local development
│   ├── migrations/             # Database migrations
│   ├── k3s/                    # Kubernetes configs
│   └── opentofu/               # Infrastructure as Code
├── pyproject.toml              # Python project config
├── requirements.txt            # Python dependencies
└── .gitignore                  # Git ignore rules
```

## Getting Started

### 1. Local Development (Docker Compose)

```bash
# First time setup
bash scripts/bootstrap.sh

# Start services
docker compose -f infrastructure/docker/docker-compose.yml up -d

# Initialize database
bash scripts/init-db.sh

# Verify setup
bash scripts/verify-setup.sh
```

Access Airflow at: http://localhost:8080

### 2. Running DAGs

The example weather DAG is located at `dags/example_01/weather_dag.py` and:
- Fetches weather data from OpenWeatherMap API
- Transforms the data into a standardized format
- Inserts the data into DuckDB

### 3. Querying Data

```bash
# Connect to DuckDB
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck

# Query weather observations
SELECT COUNT(*) as total_observations FROM weather_observations;
```

## Common Tasks

### Creating a New DAG

1. Create a new file in `dags/your_dag_name.py`
2. Define your DAG with appropriate tasks
3. Airflow will auto-discover it within 60 seconds
4. See `dags/example_01/` for a complete example

### Running Tests

```bash
# Run all tests
pytest

# Run specific test
pytest tests/unit/dags/test_weather_dag.py

# With coverage
pytest --cov=dags tests/
```

### Adding Dependencies

```bash
# Update requirements.txt
echo "new-package==1.0.0" >> requirements.txt

# Reinstall in virtual environment
pip install -r requirements.txt
```

### Deploying to K3s

See [Deployment Guide](deployment.md) for complete instructions.

## Development Workflow

1. **Create/modify DAG** in `dags/`
2. **Write tests** in `tests/`
3. **Run tests locally** with pytest
4. **Test in Airflow** via docker-compose
5. **Query results** in DuckDB
6. **Push to git** when ready

## Useful Commands

```bash
# Start all services
docker compose -f infrastructure/docker/docker-compose.yml up -d

# Stop all services
docker compose -f infrastructure/docker/docker-compose.yml down

# View logs
docker compose -f infrastructure/docker/docker-compose.yml logs -f airflow-webserver

# Connect to Airflow CLI
docker exec docker-airflow-webserver-1 airflow dags list

# Query DuckDB
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck

# Run migrations
bash scripts/init-db.sh

# Verify setup
bash scripts/verify-setup.sh

# Clean up everything
bash scripts/cleanup.sh
```

## Architecture Layers

```
┌─────────────────────────────────────────┐
│     User Interface (Airflow Web UI)     │
│         http://localhost:8080           │
└─────────────────────────────────────────┘
                    ↓
┌─────────────────────────────────────────┐
│   Orchestration Layer (Airflow)         │
│  Scheduler, Webserver, Workers, DAGs    │
└─────────────────────────────────────────┘
                    ↓
┌─────────────────────────────────────────┐
│  Message Broker & Queue (Redis)         │
│   Celery task distribution               │
└─────────────────────────────────────────┘
                    ↓
┌──────────────────────────────────────────┐
│   Metadata Store (PostgreSQL)            │
│  DAG runs, task instances, variables     │
└──────────────────────────────────────────┘
                    ↓
┌──────────────────────────────────────────┐
│    Data Warehouse (DuckDB)               │
│  Weather observations, analytics tables  │
└──────────────────────────────────────────┘
```

## Environment Variables

Key environment variables (defined in `.env`):

```bash
AIRFLOW_UID=50000                           # Your local user ID
_AIRFLOW_WWW_USER_USERNAME=airflow          # Airflow web user
_AIRFLOW_WWW_USER_PASSWORD=remove           # Airflow web password
OPENWEATHER_API_KEY=your-api-key            # Weather API key
```

## Troubleshooting

For common issues, see [Troubleshooting Guide](troubleshooting.md).

## Next Steps

- [Local Setup Guide](local-setup.md) - Detailed setup instructions
- [Architecture Documentation](architecture.md) - How everything works together
- [Example Walkthrough](examples/example-01-weather-api.md) - Weather pipeline explained

## Resources

- [Apache Airflow Documentation](https://airflow.apache.org/)
- [DuckDB Documentation](https://duckdb.org/)
- [OpenTofu Documentation](https://opentofu.org/)
- [Docker Documentation](https://docs.docker.com/)

## Project Status

- ✅ Local development environment
- ✅ Docker Compose setup
- ✅ Example DAG with DuckDB
- 🔜 K3s deployment
- 🔜 CI/CD pipelines
- 🔜 Production monitoring

## Contributing

See the main README.md in the project root for contribution guidelines.
