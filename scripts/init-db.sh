#!/bin/bash
#
# Database initialization script
# Creates schema and runs migrations on DuckDB
#

set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
PROJECT_ROOT="$( cd "$SCRIPT_DIR/.." && pwd )"
MIGRATIONS_DIR="$PROJECT_ROOT/infrastructure/migrations"

echo "==========================================="
echo "Initializing DuckDB Database"
echo "==========================================="
echo ""

# Check if DuckDB container is running
echo "Checking if DuckDB container is running..."
if ! docker ps | grep -q "duckdb"; then
    echo "❌ DuckDB container is not running."
    echo "Start it with: docker-compose -f infrastructure/docker/docker-compose.yml up -d duckdb"
    exit 1
fi
echo "✓ DuckDB container is running"

# Wait for DuckDB to be healthy
echo ""
echo "Waiting for DuckDB to be healthy..."
for i in {1..30}; do
    if docker exec docker-duckdb-1 pg_isready -U postgres > /dev/null 2>&1; then
        echo "✓ DuckDB is ready"
        break
    fi
    echo "  Waiting... ($i/30)"
    sleep 1
done

# Run migrations
echo ""
echo "Running database migrations..."
for migration in "$MIGRATIONS_DIR"/*.sql; do
    if [ -f "$migration" ]; then
        echo "Applying: $(basename "$migration")"
        export PGPASSWORD="duckdb"
        psql -h localhost -p 15432 -U postgres -d myduck -f "$migration"
        if [ $? -eq 0 ]; then
            echo "  ✓ Applied successfully"
        else
            echo "  ❌ Migration failed"
            exit 1
        fi
    fi
done

echo ""
echo "==========================================="
echo "✓ Database initialization completed!"
echo "==========================================="
echo ""
echo "Verify with:"
echo "  PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck -c '\\dt'"
echo ""
