#!/bin/bash
#
# Bootstrap script for airflow-local project
# Sets up the local development environment
#

set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
PROJECT_ROOT="$( cd "$SCRIPT_DIR/.." && pwd )"

echo "==========================================="
echo "Airflow Local - Bootstrap Setup"
echo "==========================================="
echo ""
echo "Note: This sets up a local development environment."
echo "Apache Airflow runs in Docker with its own Python environment."
echo ""

# Check if Python 3.9+ is installed
echo "Checking Python version..."
PYTHON_VERSION=$(python3 --version 2>&1 | awk '{print $2}')
MAJOR=$(echo $PYTHON_VERSION | cut -d. -f1)
MINOR=$(echo $PYTHON_VERSION | cut -d. -f2)

echo "Found Python $PYTHON_VERSION"

# Warn if Python < 3.9 but don't fail
if [ "$MAJOR" -lt 3 ] || ([ "$MAJOR" -eq 3 ] && [ "$MINOR" -lt 9 ]); then
    echo "⚠️  Python 3.9+ recommended (you have $PYTHON_VERSION)"
    echo "   Consider upgrading: https://www.python.org/downloads/"
fi

# Create virtual environment if it doesn't exist
if [ ! -d "$PROJECT_ROOT/venv" ]; then
    echo ""
    echo "Creating Python virtual environment..."
    python3 -m venv "$PROJECT_ROOT/venv"
    echo "Virtual environment created at $PROJECT_ROOT/venv"
fi

# Activate virtual environment
echo ""
echo "Activating virtual environment..."
source "$PROJECT_ROOT/venv/bin/activate"

# Upgrade pip
echo ""
echo "Upgrading pip, setuptools, and wheel..."
pip install --upgrade pip setuptools wheel

# Install dependencies
echo ""
echo "Installing project dependencies..."
echo "Note: These are supporting libraries. Apache Airflow 2.7.3 runs in Docker."
pip install -r "$PROJECT_ROOT/requirements.txt"

# Show what was installed
echo ""
echo "Installed packages for local development:"
echo "  - DuckDB - for testing database queries"
echo "  - pandas - for data transformation testing"
echo "  - pytest - for unit testing DAGs"
echo "  - requests - for HTTP API testing"
echo "  - flake8, black, isort - for code quality"
echo ""
echo "Apache Airflow runs in Docker container (python 3.11)"
echo "Your local environment (python $PYTHON_VERSION) is for development/testing only"

# Set up .env file if it doesn't exist
if [ ! -f "$PROJECT_ROOT/infrastructure/docker/.env" ]; then
    echo ""
    echo "Creating .env file from template..."
    cp "$PROJECT_ROOT/infrastructure/docker/.env.example" "$PROJECT_ROOT/infrastructure/docker/.env"
    echo "Created $PROJECT_ROOT/infrastructure/docker/.env"
    echo "⚠️  Please update the .env file with your actual values:"
    echo "   - AIRFLOW_UID: Run 'id -u' to get your user ID"
    echo "   - OPENWEATHER_API_KEY: Get from https://openweathermap.org/api"
fi

# Check Docker installation
echo ""
echo "Checking Docker installation..."
if ! command -v docker &> /dev/null; then
    echo "❌ Docker is not installed. Please install Docker Desktop."
    exit 1
fi
echo "✓ Docker is installed"

# Check docker-compose
echo ""
echo "Checking Docker Compose installation..."
if ! command -v docker-compose &> /dev/null; then
    echo "❌ Docker Compose is not installed. Please install Docker Compose."
    exit 1
fi
echo "✓ Docker Compose is installed"

echo ""
echo "==========================================="
echo "✓ Bootstrap completed successfully!"
echo "==========================================="
echo ""
echo "Next steps:"
echo "1. Edit infrastructure/docker/.env with your settings"
echo "2. Run: docker-compose -f infrastructure/docker/docker-compose.yml up -d"
echo "3. Wait for services to be healthy"
echo "4. Run: bash scripts/init-db.sh"
echo ""
