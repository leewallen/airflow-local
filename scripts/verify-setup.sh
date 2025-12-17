#!/bin/bash
#
# Verification script - Check that all services are running and configured
#

set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
PROJECT_ROOT="$( cd "$SCRIPT_DIR/.." && pwd )"

echo "==========================================="
echo "Verifying Airflow Local Setup"
echo "==========================================="
echo ""

PASSED=0
FAILED=0

# Helper function
check_service() {
    local service=$1
    local check_cmd=$2
    echo -n "Checking $service... "
    if eval "$check_cmd" > /dev/null 2>&1; then
        echo "✓"
        ((PASSED++))
    else
        echo "❌"
        ((FAILED++))
    fi
}

# Check running containers
echo "1. Docker Services:"
check_service "PostgreSQL" "docker ps | grep -q docker-postgres-1"
check_service "Redis" "docker ps | grep -q docker-redis-1"
check_service "DuckDB" "docker ps | grep -q docker-duckdb-1"
check_service "Airflow Webserver" "docker ps | grep -q docker-airflow-webserver-1"
check_service "Airflow Scheduler" "docker ps | grep -q docker-airflow-scheduler-1"
check_service "Airflow Worker" "docker ps | grep -q docker-airflow-worker-1"

echo ""
echo "2. Database Connectivity:"
check_service "PostgreSQL accessibility" "PGPASSWORD=airflow psql -h localhost -p 5432 -U airflow -d airflow -c 'SELECT 1' > /dev/null 2>&1"
check_service "DuckDB accessibility" "PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck -c 'SELECT 1' > /dev/null 2>&1"

echo ""
echo "3. Airflow Configuration:"
AIRFLOW_CONTAINER=$(docker ps --format "{{.Names}}" | grep airflow-webserver)
if [ -n "$AIRFLOW_CONTAINER" ]; then
    check_service "Airflow webserver health" "docker exec $AIRFLOW_CONTAINER curl -f http://localhost:8080/health > /dev/null 2>&1"
    check_service "DuckDB connection exists" "docker exec $AIRFLOW_CONTAINER airflow connections get duckdb_connection > /dev/null 2>&1"
    check_service "OpenWeatherMap connection exists" "docker exec $AIRFLOW_CONTAINER airflow connections get openweather_api > /dev/null 2>&1"
    check_service "Weather DAG loaded" "docker exec $AIRFLOW_CONTAINER airflow dags list 2>/dev/null | grep -q fetch_weather_data"
else
    echo "⚠️  Airflow webserver container not found"
    ((FAILED++))
fi

echo ""
echo "4. Database Schema:"
check_service "weather_observations table exists" "PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck -c '\\dt weather_observations' 2>/dev/null | grep -q weather_observations"

echo ""
echo "==========================================="
echo "Results: $PASSED passed, $FAILED failed"
echo "==========================================="

if [ $FAILED -eq 0 ]; then
    echo "✓ All checks passed!"
    exit 0
else
    echo "❌ Some checks failed. Please review the output above."
    exit 1
fi
