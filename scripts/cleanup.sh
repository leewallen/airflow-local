#!/bin/bash
#
# Cleanup script - Remove all services and reset local environment
#

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
PROJECT_ROOT="$( cd "$SCRIPT_DIR/.." && pwd )"

echo "==========================================="
echo "Cleaning up Airflow Local Environment"
echo "==========================================="
echo ""

# Confirm cleanup
read -p "This will stop and remove all Docker containers. Continue? (y/N) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Cleanup cancelled."
    exit 0
fi

echo ""
echo "Stopping Docker containers..."
cd "$PROJECT_ROOT/infrastructure/docker"
docker compose down

echo ""
echo "Removing volumes (optional)..."
read -p "Remove Docker volumes (this deletes all data)? (y/N) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo "Removing volumes..."
    docker compose down -v
fi

echo ""
echo "Cleaning up temporary files..."
rm -f "$PROJECT_ROOT/infrastructure/opentofu/example-01/.dag-config.env"
rm -f "$PROJECT_ROOT/infrastructure/opentofu/example-01/dag-deployment/.dag-config.env"

echo ""
echo "==========================================="
echo "✓ Cleanup completed!"
echo "==========================================="
echo ""
echo "To reset completely, you can also:"
echo "1. Remove terraform state: rm -rf infrastructure/opentofu/*/.terraform infrastructure/opentofu/*/terraform.tfstate*"
echo "2. Remove virtual environment: rm -rf venv"
echo ""
