#!/bin/bash
# Wrapper script to restore weather data to DuckDB
# This script copies the backup file and Python restore script to the Airflow container and runs it

set -e

# Get the directory containing this script
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

# Find project root (directory containing .git)
PROJECT_ROOT="$SCRIPT_DIR"
while [ ! -d "$PROJECT_ROOT/.git" ] && [ "$PROJECT_ROOT" != "/" ]; do
    PROJECT_ROOT="$( cd "$PROJECT_ROOT/.." && pwd )"
done

if [ ! -d "$PROJECT_ROOT/.git" ]; then
    echo -e "${RED}❌ Error: Could not find project root (no .git directory found)${NC}"
    exit 1
fi

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo -e "${BLUE}═══════════════════════════════════════════════════════════════${NC}"
echo -e "${BLUE}  Weather Data Restore Utility${NC}"
echo -e "${BLUE}═══════════════════════════════════════════════════════════════${NC}"
echo ""

# Check if Docker container is running
if ! docker ps | grep -q airflow-scheduler; then
    echo -e "${RED}❌ Error: Airflow scheduler container is not running${NC}"
    echo -e "${YELLOW}   Please start Airflow first: ./restart-airflow.sh${NC}"
    exit 1
fi

# Parse arguments
INPUT_FILE=""
FORCE=""
APPEND=""

while [[ $# -gt 0 ]]; do
    case $1 in
        -i|--input)
            INPUT_FILE="$2"
            shift 2
            ;;
        -f|--force)
            FORCE="--force"
            shift
            ;;
        -a|--append)
            APPEND="--append"
            shift
            ;;
        -h|--help)
            echo "Usage: ./restore.sh --input BACKUP_FILE [OPTIONS]"
            echo ""
            echo "Options:"
            echo "  -i, --input FILE   Input backup JSON file (required)"
            echo "  -f, --force        Skip confirmation prompt (dangerous!)"
            echo "  -a, --append       Append data instead of truncating first"
            echo "  -h, --help         Show this help message"
            echo ""
            echo "Examples:"
            echo "  ./restore.sh --input backup.json"
            echo "  ./restore.sh --input backup.json --force"
            echo "  ./restore.sh --input backup.json --append"
            exit 0
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            exit 1
            ;;
    esac
done

# Check if input file is provided
if [ -z "$INPUT_FILE" ]; then
    echo -e "${RED}❌ Error: Input backup file is required${NC}"
    echo ""
    echo "Usage: ./restore.sh --input BACKUP_FILE"
    echo ""
    echo "Available backups in current directory:"
    ls -lh ./weather_observations_backup_*.json 2>/dev/null || echo "  No backups found in current directory"
    exit 1
fi

# Check if input file exists
if [ ! -f "$INPUT_FILE" ]; then
    echo -e "${RED}❌ Error: Backup file not found: $INPUT_FILE${NC}"
    exit 1
fi

# Copy restore script to container and fix ownership
echo -e "${BLUE}Step 1: Copying restore script to Airflow container...${NC}"
docker cp "$PROJECT_ROOT/scripts/restore_weather_data.py" airflow-scheduler:/tmp/restore_weather_data.py
docker exec --user root airflow-scheduler chown airflow:root /tmp/restore_weather_data.py
echo -e "${GREEN}✓${NC} Script copied"
echo ""

# Copy backup file to container
BACKUP_FILENAME=$(basename "$INPUT_FILE")
echo -e "${BLUE}Step 2: Copying backup file to Airflow container...${NC}"
docker cp "$INPUT_FILE" "airflow-scheduler:/tmp/$BACKUP_FILENAME"
echo -e "${GREEN}✓${NC} Backup file copied: $BACKUP_FILENAME"
echo ""

# Build command
CMD="python3 /tmp/restore_weather_data.py --input /tmp/$BACKUP_FILENAME"
if [ -n "$FORCE" ]; then
    CMD="$CMD $FORCE"
fi
if [ -n "$APPEND" ]; then
    CMD="$CMD $APPEND"
fi

# Run restore inside container
echo -e "${BLUE}Step 3: Running restore inside container...${NC}"
docker exec -i airflow-scheduler $CMD

echo ""
echo -e "${GREEN}═══════════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}✅ Restore process completed!${NC}"
echo -e "${GREEN}═══════════════════════════════════════════════════════════════${NC}"
echo ""
