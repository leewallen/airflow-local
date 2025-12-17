#!/bin/bash

###############################################################################
# Weather Aggregate Report - 14 Day Summary
#
# This script queries the weather_observations table in DuckDB and generates
# a markdown formatted report of aggregate weather statistics for the past 14 days.
#
# Usage:
#   ./weather_aggregate_report.sh [options]
#
# Options:
#   -h, --help              Show this help message
#   -d, --db PATH           Path to DuckDB database file (default: auto-detect)
#   -l, --location          Include location information
#   -c, --conditions        Include weather condition breakdown
#   -v, --verbose           Show SQL queries being executed
#
# Examples:
#   ./weather_aggregate_report.sh
#   ./weather_aggregate_report.sh -d /path/to/airflow.duckdb -l -c
#   ./weather_aggregate_report.sh --verbose
#
###############################################################################

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default values
DDB_PATH=""
SHOW_LOCATION=false
SHOW_CONDITIONS=false
VERBOSE=false

# Function to print colored output
print_info() {
    echo -e "${BLUE}ℹ${NC} $1"
}

print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1" >&2
}

print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
}

# Function to show help
show_help() {
    head -n 24 "$0" | tail -n 22
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -h|--help)
            show_help
            exit 0
            ;;
        -d|--db)
            DDB_PATH="$2"
            shift 2
            ;;
        -l|--location)
            SHOW_LOCATION=true
            shift
            ;;
        -c|--conditions)
            SHOW_CONDITIONS=true
            shift
            ;;
        -v|--verbose)
            VERBOSE=true
            shift
            ;;
        *)
            print_error "Unknown option: $1"
            show_help
            exit 1
            ;;
    esac
done

# Function to check if duckdb CLI is available
check_duckdb_cli() {
    if command -v duckdb &> /dev/null; then
        return 0
    else
        return 1
    fi
}

# Function to find DuckDB database
find_duckdb() {
    local search_paths=(
        "/Users/leewallen/repos/leewallen/airflow-local/duckdb_data/airflow.duckdb"
        "/var/lib/duckdb/airflow.duckdb"
        "./airflow.duckdb"
    )

    # Try to get docker volume path
    local docker_path
    if docker_path=$(docker volume inspect airflow-duckdb-data --format '{{.Mountpoint}}' 2>/dev/null); then
        search_paths+=("$docker_path/airflow.duckdb")
    fi

    for path in "${search_paths[@]}"; do
        if [ -f "$path" 2>/dev/null ]; then
            echo "$path"
            return 0
        fi
    done

    return 1
}

# Function to execute SQL query via Docker
execute_query_docker() {
    local query="$1"

    if [ "$VERBOSE" = true ]; then
        print_info "Executing query via Docker..."
        echo "$query" | sed 's/^/  /'
    fi

    docker exec airflow-duckdb duckdb myduck << EOF
$query
EOF
}

# Function to execute SQL query via CLI
execute_query_cli() {
    local query="$1"

    if [ "$VERBOSE" = true ]; then
        print_info "Executing query via DuckDB CLI..."
        echo "$query" | sed 's/^/  /'
    fi

    duckdb "$DDB_PATH" "$query"
}

# Determine execution method
USE_DOCKER=false
if check_duckdb_cli; then
    # Try to find database file
    if [ -z "$DDB_PATH" ]; then
        if DDB_PATH=$(find_duckdb); then
            print_info "Found DuckDB database at: $DDB_PATH"
        else
            print_warning "Could not find DuckDB database file locally"
            print_info "Attempting to use Docker container..."
            USE_DOCKER=true
        fi
    fi

    # Verify database exists if not using Docker
    if [ "$USE_DOCKER" = false ] && [ ! -f "$DDB_PATH" ]; then
        print_error "Database file not found: $DDB_PATH"
        exit 1
    fi

    if [ "$USE_DOCKER" = false ]; then
        print_success "Using DuckDB CLI with database: $DDB_PATH"
        execute_query() {
            execute_query_cli "$1"
        }
    else
        print_success "Using Docker container for DuckDB"
        execute_query() {
            execute_query_docker "$1"
        }
    fi
else
    # DuckDB CLI not available, try Docker
    print_info "DuckDB CLI not found in PATH"
    print_info "Attempting to use Docker container..."

    if ! docker ps --filter "name=airflow-duckdb" --quiet | grep -q .; then
        print_error "Could not find airflow-duckdb container"
        print_info "Please ensure Docker is running and container exists"
        exit 1
    fi

    print_success "Using Docker container for DuckDB"
    USE_DOCKER=true
    execute_query() {
        execute_query_docker "$1"
    }
fi

# Main query for aggregate data
MAIN_QUERY="
SELECT
    ROUND(COUNT(*) as observations_count,
    ROUND(AVG(temp)::numeric, 1) as avg_temp_k,
    ROUND(MIN(temp)::numeric, 1) as min_temp_k,
    ROUND(MAX(temp)::numeric, 1) as max_temp_k,
    ROUND(AVG(temp) - 273.15, 1) as avg_temp_c,
    ROUND((AVG(temp) - 273.15) * 9/5 + 32, 1) as avg_temp_f,
    ROUND((MIN(temp) - 273.15) * 9/5 + 32, 1) as min_temp_f,
    ROUND((MAX(temp) - 273.15) * 9/5 + 32, 1) as max_temp_f,
    ROUND(AVG(humidity)::numeric, 1) as avg_humidity_pct,
    ROUND(AVG(wind_speed)::numeric, 2) as avg_wind_mps,
    ROUND(AVG(wind_speed) * 2.237, 1) as avg_wind_mph,
    ROUND(AVG(wind_speed) * 3.6, 1) as avg_wind_kph,
    ROUND(MAX(wind_speed) * 2.237, 1) as max_wind_mph,
    ROUND(COALESCE(SUM(rain_1h), 0)::numeric, 2) as total_rain_mm,
    ROUND(COALESCE(SUM(snow_1h), 0)::numeric, 2) as total_snow_mm,
    ROUND(AVG(cloudiness)::numeric, 1) as avg_cloudiness_pct,
    ROUND(AVG(pressure)::numeric, 1) as avg_pressure_hpa,
    ROUND(AVG(visibility)::numeric, 0) as avg_visibility_m,
    MIN(observation_time)::varchar as earliest_observation,
    MAX(observation_time)::varchar as latest_observation
FROM weather_observations
WHERE observation_time >= NOW() - INTERVAL '14 days'
"

# Location query
LOCATION_QUERY="
SELECT DISTINCT
    city_name,
    COUNT(*) as observation_count,
    ROUND(AVG(temp) - 273.15, 1) as avg_temp_c,
    ROUND((AVG(temp) - 273.15) * 9/5 + 32, 1) as avg_temp_f,
    ROUND(MIN(temp) - 273.15, 1) as min_temp_c,
    ROUND((MIN(temp) - 273.15) * 9/5 + 32, 1) as min_temp_f,
    ROUND(MAX(temp) - 273.15, 1) as max_temp_c,
    ROUND((MAX(temp) - 273.15) * 9/5 + 32, 1) as max_temp_f
FROM weather_observations
WHERE observation_time >= NOW() - INTERVAL '14 days'
GROUP BY city_name
ORDER BY city_name
"

# Conditions query
CONDITIONS_QUERY="
SELECT
    weather_main,
    COUNT(*) as occurrences,
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM weather_observations WHERE observation_time >= NOW() - INTERVAL '14 days'), 1) as percentage,
    ROUND(AVG(temp) - 273.15, 1) as avg_temp_c,
    ROUND((AVG(temp) - 273.15) * 9/5 + 32, 1) as avg_temp_f,
    ROUND(AVG(cloudiness)::numeric, 0) as avg_cloudiness_pct
FROM weather_observations
WHERE observation_time >= NOW() - INTERVAL '14 days'
    AND weather_main IS NOT NULL
GROUP BY weather_main
ORDER BY occurrences DESC
"

# Execute main query
print_info "Fetching 14-day aggregate weather data..."
RESULT=$(execute_query "$MAIN_QUERY")

# Parse result
read -r obs_count avg_temp_k min_temp_k max_temp_k avg_temp_c avg_temp_f min_temp_f max_temp_f \
    avg_humidity wind_mps avg_wind_mph avg_wind_kph max_wind_mph \
    total_rain total_snow avg_cloud avg_pressure avg_visibility \
    earliest latest <<< "$RESULT"

# Output markdown report
cat << EOF
# Weather Observations Report - Last 14 Days

## Summary Statistics

| Metric | Value |
|--------|-------|
| Total Observations | $obs_count |
| Date Range | $earliest to $latest |
| | |
| **Temperature** | |
| Average | ${avg_temp_f}°F (${avg_temp_c}°C) |
| Minimum | ${min_temp_f}°F ($(echo "$min_temp_k - 273.15" | bc)°C) |
| Maximum | ${max_temp_f}°F ($(echo "$max_temp_k - 273.15" | bc)°C) |
| | |
| **Wind** | |
| Average Speed | ${avg_wind_mph} mph (${avg_wind_kph} km/h) |
| Maximum Speed | ${max_wind_mph} mph |
| | |
| **Precipitation** | |
| Total Rain | ${total_rain} mm |
| Total Snow | ${total_snow} mm |
| | |
| **Other Metrics** | |
| Average Humidity | ${avg_humidity}% |
| Average Cloud Cover | ${avg_cloud}% |
| Average Visibility | ${avg_visibility_m} m |
| Average Pressure | ${avg_pressure} hPa |

EOF

# Location breakdown (if requested)
if [ "$SHOW_LOCATION" = true ]; then
    print_info "Fetching location-specific data..."

    cat << 'EOF'

## Location Breakdown

EOF

    # Create location table
    LOCATION_RESULT=$(execute_query "$LOCATION_QUERY")

    echo "| Location | Observations | Avg Temp (°F) | Min Temp (°F) | Max Temp (°F) |"
    echo "|----------|--------------|---------------|---------------|---------------|"

    while IFS='|' read -r city obs avg_c avg_f min_c min_f max_c max_f; do
        city=$(echo "$city" | xargs)  # trim whitespace
        if [ -n "$city" ]; then
            printf "| %-30s | %12s | %13s | %13s | %13s |\n" \
                "$city" "$obs" "$avg_f" "$min_f" "$max_f"
        fi
    done <<< "$LOCATION_RESULT"
fi

# Weather conditions breakdown (if requested)
if [ "$SHOW_CONDITIONS" = true ]; then
    print_info "Fetching weather condition data..."

    cat << 'EOF'

## Weather Conditions Breakdown

EOF

    # Create conditions table
    CONDITIONS_RESULT=$(execute_query "$CONDITIONS_QUERY")

    echo "| Condition | Count | Percentage | Avg Temp (°F) | Avg Cloud Cover |"
    echo "|-----------|-------|-----------|---------------|-----------------|"

    while IFS='|' read -r condition count pct avg_c avg_f avg_cloud; do
        condition=$(echo "$condition" | xargs)  # trim whitespace
        if [ -n "$condition" ]; then
            printf "| %-15s | %5s | %9s%% | %13s | %15s%% |\n" \
                "$condition" "$count" "$pct" "$avg_f" "$avg_cloud"
        fi
    done <<< "$CONDITIONS_RESULT"
fi

print_success "Report generation complete!"
