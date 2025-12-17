#!/bin/bash
# Wrapper script to backup weather data from DuckDB
# This script copies the Python backup script to the Airflow container and runs it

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
echo -e "${BLUE}  Weather Data Backup Utility${NC}"
echo -e "${BLUE}═══════════════════════════════════════════════════════════════${NC}"
echo ""

# Check if Docker container is running
if ! docker ps | grep -q airflow-scheduler; then
    echo -e "${RED}❌ Error: Airflow scheduler container is not running${NC}"
    echo -e "${YELLOW}   Please start Airflow first: ./restart-airflow.sh${NC}"
    exit 1
fi

# Parse arguments
DAYS=""
OUTPUT_FILE=""

while [[ $# -gt 0 ]]; do
    case $1 in
        -d|--days)
            DAYS="$2"
            shift 2
            ;;
        -o|--output)
            OUTPUT_FILE="$2"
            shift 2
            ;;
        -h|--help)
            echo "Usage: ./backup.sh [OPTIONS]"
            echo ""
            echo "Options:"
            echo "  -d, --days N       Backup only last N days of data"
            echo "  -o, --output FILE  Output filename (default: timestamped)"
            echo "  -h, --help         Show this help message"
            echo ""
            echo "Examples:"
            echo "  ./backup.sh                        # Backup all data"
            echo "  ./backup.sh --days 30              # Backup last 30 days"
            echo "  ./backup.sh --output my_backup.json"
            exit 0
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            exit 1
            ;;
    esac
done

# Copy Python script to container and fix ownership
echo -e "${BLUE}Step 1: Copying backup script to Airflow container...${NC}"
docker cp "$PROJECT_ROOT/scripts/backup_weather_data.py" airflow-scheduler:/tmp/backup_weather_data.py
docker exec --user root airflow-scheduler chown airflow:root /tmp/backup_weather_data.py
echo -e "${GREEN}✓${NC} Script copied"
echo ""

# Build command
CMD="python3 /tmp/backup_weather_data.py"
if [ -n "$DAYS" ]; then
    CMD="$CMD --days $DAYS"
fi
if [ -n "$OUTPUT_FILE" ]; then
    CMD="$CMD --output /tmp/$OUTPUT_FILE"
fi

# Run backup inside container
echo -e "${BLUE}Step 2: Running backup inside container...${NC}"
docker exec airflow-scheduler $CMD

# Find the backup file (if no output file specified, it will be timestamped)
if [ -z "$OUTPUT_FILE" ]; then
    echo ""
    echo -e "${BLUE}Step 3: Finding backup file...${NC}"
    BACKUP_FILE=$(docker exec airflow-scheduler sh -c "ls -t /tmp/weather_observations_backup_*.json 2>/dev/null | head -1")
else
    BACKUP_FILE="/tmp/$OUTPUT_FILE"
fi

if [ -z "$BACKUP_FILE" ]; then
    echo -e "${YELLOW}⚠️  Could not find backup file in container${NC}"
    echo -e "${YELLOW}   Backup may have been created in /tmp directory${NC}"
    echo -e "${YELLOW}   Run: docker exec airflow-scheduler ls -la /tmp/*.json${NC}"
    exit 0
fi

echo -e "${GREEN}✓${NC} Found backup: $BACKUP_FILE"
echo ""

# Copy backup file from container to host
BACKUP_FILENAME=$(basename "$BACKUP_FILE")
echo -e "${BLUE}Step 4: Copying backup from container to host...${NC}"
docker cp "airflow-scheduler:$BACKUP_FILE" "./$BACKUP_FILENAME"
echo -e "${GREEN}✓${NC} Backup saved to: $(pwd)/$BACKUP_FILENAME"
echo ""

echo -e "${GREEN}═══════════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}✅ Backup completed successfully!${NC}"
echo -e "${GREEN}═══════════════════════════════════════════════════════════════${NC}"
echo ""
echo -e "Backup file: ${BLUE}$BACKUP_FILENAME${NC}"
echo ""
