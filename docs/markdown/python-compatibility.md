# Python Version Compatibility

## Overview

Apache Airflow has specific Python version requirements that don't always match your system Python version. This document explains how we handle this in the project.

## Current Situation

- **Your System Python**: 3.13.3 (too new for Airflow 2.7.x)
- **Airflow in Docker**: 2.7.3 (requires Python < 3.12)
- **Local Development**: Uses Python 3.13.3 ✓ (now compatible)

## How It Works

### Docker Container (Airflow Runtime)

The Docker container has its own Python environment bundled with the Airflow image:

```dockerfile
# Inside apache/airflow:2.7.3 Docker image
Python 3.11.8  ← Isolated environment for Airflow
```

Your system Python version doesn't affect the Docker container.

### Local Virtual Environment (Development)

Your local `venv/` has two purposes:

1. **Run utility scripts** (bootstrap, init-db, verify)
2. **Run tests locally** (pytest for DAG testing)

These don't require the full Apache Airflow package, only supporting libraries.

## Dependencies Explained

### In Docker (docker-compose.yml)
- Apache Airflow 2.7.3 ← Runs inside container
- All Airflow dependencies ← Included in image

### Locally (requirements.txt)
- ✓ DuckDB (test database queries)
- ✓ psycopg2 (test database connections)
- ✓ pandas (test data transformations)
- ✓ pytest (run unit tests)
- ✓ requests (test API calls)
- ✗ Apache Airflow (NOT needed locally, runs in Docker)

## If You Need Local Airflow Testing

If you want to test DAG syntax or operators locally WITHOUT Docker:

### Option 1: Downgrade Python to 3.11

```bash
# Using pyenv
pyenv install 3.11.8
pyenv local 3.11.8

# Or using conda
conda create -n airflow-dev python=3.11
conda activate airflow-dev
```

Then install full requirements:

```bash
pip install apache-airflow==2.7.3
pip install -r requirements.txt
```

### Option 2: Use Python 3.8-3.11

The bootstrap script requires Python 3.9+, so you can use:
- Python 3.9.x
- Python 3.10.x
- Python 3.11.x

But NOT 3.12+ with Airflow 2.7.x.

### Option 3: Create Separate Requirements File

Create `requirements-airflow.txt`:

```
# For local Airflow testing (requires Python 3.9-3.11)
apache-airflow==2.7.3
apache-airflow-providers-postgres>=5.9.0
apache-airflow-providers-http>=4.6.0
-r requirements.txt
```

Then create a separate venv:

```bash
python3.11 -m venv venv-airflow
source venv-airflow/bin/activate
pip install -r requirements-airflow.txt
```

## Best Practice

**Recommended approach**: Keep local venv minimal (no Airflow), test DAGs in Docker:

```bash
# Local venv (Python 3.13)
source venv/bin/activate
pip install -r requirements.txt
# Only libraries, no Airflow

# Test DAGs in Docker container
docker compose exec airflow-webserver airflow dags test fetch_weather_data 2024-01-01

# Or run pytest against DAG code
pytest tests/unit/dags/test_weather_dag.py
```

This gives you:
- ✓ Development environment works with Python 3.13+
- ✓ DAGs tested in same Python as production (3.11)
- ✓ No version conflicts
- ✓ Faster to set up

## Troubleshooting

### Error: "could not find a version that satisfies the requirement apache-airflow==2.7.3"

**Cause**: Your Python version is too new (3.12+)

**Solution**: Remove Airflow from local requirements, test in Docker instead

```bash
# Remove airflow-specific lines from requirements.txt
pip install -r requirements.txt  # Only supporting libraries
```

### Error: "Requires-Python ~=3.8,<3.12"

**Cause**: Package requires Python < 3.12, but you have 3.12 or 3.13

**Solution**: Same as above - use Docker for testing

### Error: "Could not find a version that matches"

**Cause**: Multiple version incompatibilities

**Solution**:
```bash
# Clear venv and reinstall
rm -rf venv/
python3 -m venv venv
source venv/bin/activate
pip install --upgrade pip setuptools wheel
pip install -r requirements.txt
```

## Version Matrix

### Python Compatibility

| Python | Airflow 2.7.x | Airflow 2.10+ | Airflow 3.0+ | Recommended |
|--------|---------------|---------------|--------------|-------------|
| 3.8.x  | ✓             | ✓             | ✗            | 2.10+       |
| 3.9.x  | ✓             | ✓             | ✓            | 2.10+ or 3.0+ |
| 3.10.x | ✓             | ✓             | ✓            | 2.10+ or 3.0+ |
| 3.11.x | ✓             | ✓             | ✓            | 2.10+ or 3.0+ |
| 3.12.x | ✗             | ✓             | ✓            | 2.10+ or 3.0+ |
| 3.13.x | ✗             | ✓             | ✓            | 2.10+ or 3.0+ |

### Docker Images

| Image | Python | Airflow | Notes |
|-------|--------|---------|-------|
| apache/airflow:2.7.3 | 3.11 | 2.7.3 | Current project setup |
| apache/airflow:2.10.x | 3.11 | 2.10+ | Compatible with Python 3.12+ development |
| apache/airflow:3.0.x | 3.12 | 3.0+ | Latest version |

## Next Steps

1. **Install dependencies**:
   ```bash
   pip install -r requirements.txt
   ```

2. **Run bootstrap** (it will now work):
   ```bash
   bash scripts/bootstrap.sh
   ```

3. **Test the setup**:
   ```bash
   bash scripts/verify-setup.sh
   ```

4. **Run tests locally**:
   ```bash
   pytest tests/
   ```

## Further Reading

- [Apache Airflow - Supported Versions](https://airflow.apache.org/docs/apache-airflow/stable/installation/supported-versions.html)
- [Python Downloads](https://www.python.org/downloads/)
- [pyenv for Python Version Management](https://github.com/pyenv/pyenv)
- [Conda for Environment Management](https://conda.io/)
