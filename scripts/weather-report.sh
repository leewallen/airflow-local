#!/bin/bash
#
# Weather Report Script - Query DuckDB weather_observations
# Displays formatted weather statistics and trends
#

set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
PROJECT_ROOT="$( cd "$SCRIPT_DIR/.." && pwd )"

# Colors
HEADER='\033[1;36m'
SECTION='\033[0;33m'
SUCCESS='\033[0;32m'
ERROR='\033[0;31m'
NORMAL='\033[0m'
DIVIDER='\033[0;37m'

# Configuration
DB_HOST="localhost"
DB_PORT="15432"
DB_USER="postgres"
DB_PASSWORD="duckdb"
DB_NAME="myduck"

# Helper functions
print_header() {
    echo ""
    echo -e "${HEADER}╔════════════════════════════════════════════════════════════════╗${NORMAL}"
    echo -e "${HEADER}║ $1${NORMAL}"
    echo -e "${HEADER}╚════════════════════════════════════════════════════════════════╝${NORMAL}"
}

print_section() {
    echo ""
    echo -e "${SECTION}━━━ $1 ━━━${NORMAL}"
}

print_divider() {
    echo -e "${DIVIDER}────────────────────────────────────────────────────────────────${NORMAL}"
}

format_temp() {
    # Convert Kelvin to Celsius and Fahrenheit
    local kelvin=$1
    local celsius=$(echo "scale=1; $kelvin - 273.15" | bc)
    local fahrenheit=$(echo "scale=1; ($kelvin - 273.15) * 9/5 + 32" | bc)
    echo "${celsius}°C (${fahrenheit}°F)"
}

run_query() {
    PGPASSWORD=$DB_PASSWORD psql -h $DB_HOST -p $DB_PORT -U $DB_USER -d $DB_NAME -t -A -F '|' -c "$1"
}

# Main script
main() {
    print_header "WEATHER OBSERVATIONS REPORT"

    # Check if table exists
    TABLE_EXISTS=$(run_query "SELECT COUNT(*) FROM information_schema.tables WHERE table_name = 'weather_observations';")

    if [ "$TABLE_EXISTS" -eq 0 ]; then
        echo -e "${ERROR}Error: weather_observations table not found${NORMAL}"
        exit 1
    fi

    # ========== DATA SUMMARY ==========
    print_section "Data Summary"

    TOTAL_COUNT=$(run_query "SELECT COUNT(*) FROM weather_observations;")
    LATEST=$(run_query "SELECT observation_time FROM weather_observations ORDER BY observation_time DESC LIMIT 1;")
    EARLIEST=$(run_query "SELECT observation_time FROM weather_observations ORDER BY observation_time ASC LIMIT 1;")

    echo "Total Observations: ${SUCCESS}${TOTAL_COUNT}${NORMAL}"
    echo "Latest Reading: ${LATEST}"
    echo "Earliest Reading: ${EARLIEST}"

    # ========== CURRENT CONDITIONS ==========
    print_section "Latest Weather Conditions"

    # Get latest weather observation
    WEATHER_DATA=$(run_query "
        SELECT
            city_name,
            ROUND(temp::numeric, 2),
            ROUND(feels_like::numeric, 2),
            humidity,
            pressure,
            weather_main,
            ROUND(wind_speed::numeric, 2),
            cloudiness,
            COALESCE(ROUND(rain_1h::numeric, 2), 0)
        FROM weather_observations
        ORDER BY observation_time DESC
        LIMIT 1;
    ")

    # Parse with awk using | delimiter
    CITY=$(echo "$WEATHER_DATA" | awk -F'|' '{print $1}')
    TEMP=$(echo "$WEATHER_DATA" | awk -F'|' '{print $2}')
    FEELS_LIKE=$(echo "$WEATHER_DATA" | awk -F'|' '{print $3}')
    HUMIDITY=$(echo "$WEATHER_DATA" | awk -F'|' '{print $4}')
    PRESSURE=$(echo "$WEATHER_DATA" | awk -F'|' '{print $5}')
    WEATHER_MAIN=$(echo "$WEATHER_DATA" | awk -F'|' '{print $6}')
    WIND_SPEED=$(echo "$WEATHER_DATA" | awk -F'|' '{print $7}')
    CLOUDINESS=$(echo "$WEATHER_DATA" | awk -F'|' '{print $8}')
    RAIN_1H=$(echo "$WEATHER_DATA" | awk -F'|' '{print $9}')

    echo "Location: ${SUCCESS}${CITY}${NORMAL}"
    echo "Current Condition: ${WEATHER_MAIN} (${CLOUDINESS}% cloud cover)"
    echo "Temperature: $(format_temp $TEMP)"
    echo "Feels Like: $(format_temp $FEELS_LIKE)"
    echo "Humidity: ${HUMIDITY}%"
    echo "Pressure: ${PRESSURE} hPa"
    echo "Wind Speed: ${WIND_SPEED} m/s"
    echo "Recent Rainfall (1h): ${RAIN_1H} mm"

    # ========== TEMPERATURE STATISTICS ==========
    print_section "Temperature Statistics"

    TEMP_DATA=$(run_query "
        SELECT
            ROUND(MIN(temp)::numeric, 2),
            (SELECT observation_time FROM weather_observations WHERE temp = (SELECT MIN(temp) FROM weather_observations) LIMIT 1),
            ROUND(MAX(temp)::numeric, 2),
            (SELECT observation_time FROM weather_observations WHERE temp = (SELECT MAX(temp) FROM weather_observations) LIMIT 1),
            ROUND(AVG(temp)::numeric, 2)
        FROM weather_observations;
    ")

    MIN_TEMP=$(echo "$TEMP_DATA" | awk -F'|' '{print $1}')
    MIN_TEMP_TIME=$(echo "$TEMP_DATA" | awk -F'|' '{print $2}')
    MAX_TEMP=$(echo "$TEMP_DATA" | awk -F'|' '{print $3}')
    MAX_TEMP_TIME=$(echo "$TEMP_DATA" | awk -F'|' '{print $4}')
    AVG_TEMP=$(echo "$TEMP_DATA" | awk -F'|' '{print $5}')

    echo "Average: $(format_temp $AVG_TEMP)"
    echo "Minimum: $(format_temp $MIN_TEMP) at ${MIN_TEMP_TIME}"
    echo "Maximum: $(format_temp $MAX_TEMP) at ${MAX_TEMP_TIME}"

    # ========== WIND STATISTICS ==========
    print_section "Wind Statistics"

    WIND_DATA=$(run_query "
        SELECT
            ROUND(AVG(wind_speed)::numeric, 2),
            ROUND(MIN(wind_speed)::numeric, 2),
            ROUND(MAX(wind_speed)::numeric, 2)
        FROM weather_observations;
    ")

    AVG_WIND=$(echo "$WIND_DATA" | awk -F'|' '{print $1}')
    MIN_WIND=$(echo "$WIND_DATA" | awk -F'|' '{print $2}')
    MAX_WIND=$(echo "$WIND_DATA" | awk -F'|' '{print $3}')

    echo "Average Wind Speed: ${AVG_WIND} m/s"
    echo "Minimum Wind Speed: ${MIN_WIND} m/s"
    echo "Maximum Wind Speed: ${MAX_WIND} m/s"

    # ========== HUMIDITY STATISTICS ==========
    print_section "Humidity Statistics"

    HUMIDITY_DATA=$(run_query "
        SELECT
            ROUND(AVG(humidity)::numeric, 1),
            MIN(humidity),
            MAX(humidity)
        FROM weather_observations;
    ")

    AVG_HUMIDITY=$(echo "$HUMIDITY_DATA" | awk -F'|' '{print $1}')
    MIN_HUMIDITY=$(echo "$HUMIDITY_DATA" | awk -F'|' '{print $2}')
    MAX_HUMIDITY=$(echo "$HUMIDITY_DATA" | awk -F'|' '{print $3}')

    echo "Average: ${AVG_HUMIDITY}%"
    echo "Minimum: ${MIN_HUMIDITY}%"
    echo "Maximum: ${MAX_HUMIDITY}%"

    # ========== PRESSURE STATISTICS ==========
    print_section "Pressure Statistics"

    PRESSURE_DATA=$(run_query "
        SELECT
            ROUND(AVG(pressure)::numeric, 1),
            MIN(pressure),
            MAX(pressure)
        FROM weather_observations;
    ")

    AVG_PRESSURE=$(echo "$PRESSURE_DATA" | awk -F'|' '{print $1}')
    MIN_PRESSURE=$(echo "$PRESSURE_DATA" | awk -F'|' '{print $2}')
    MAX_PRESSURE=$(echo "$PRESSURE_DATA" | awk -F'|' '{print $3}')

    echo "Average: ${AVG_PRESSURE} hPa"
    echo "Minimum: ${MIN_PRESSURE} hPa"
    echo "Maximum: ${MAX_PRESSURE} hPa"

    # ========== PRECIPITATION FORECAST ==========
    print_section "Precipitation Forecast (Next 4 Hours)"

    TOTAL_RAIN=$(run_query "
        SELECT COALESCE(ROUND(SUM(rain_1h)::numeric, 2), 0)
        FROM weather_observations
        WHERE observation_time >= (SELECT MAX(observation_time) FROM weather_observations) - INTERVAL '4 hours'
        AND rain_1h IS NOT NULL;
    ")

    RAIN_COUNT=$(run_query "
        SELECT COUNT(*)
        FROM weather_observations
        WHERE observation_time >= (SELECT MAX(observation_time) FROM weather_observations) - INTERVAL '4 hours'
        AND rain_1h > 0;
    ")

    if [ "$(echo "$TOTAL_RAIN > 0" | bc)" -eq 1 ]; then
        echo -e "${ERROR}Expected Rainfall: ${TOTAL_RAIN} mm${NORMAL}"
        echo "Rainy Periods: ${RAIN_COUNT} observations"
    else
        echo -e "${SUCCESS}No significant rain expected${NORMAL}"
    fi

    # ========== WEATHER FREQUENCY ==========
    print_section "Weather Conditions (Most Common)"

    run_query "
        SELECT
            weather_main,
            COUNT(*) as frequency,
            ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM weather_observations)::numeric, 1) as percentage
        FROM weather_observations
        WHERE weather_main IS NOT NULL
        GROUP BY weather_main
        ORDER BY frequency DESC
        LIMIT 5;
    " | column -t -s '|'

    # ========== LAST 10 OBSERVATIONS ==========
    print_section "Last 10 Observations"

    echo "Time                 Temp         Humidity   Condition       Wind"
    echo "────────────────────────────────────────────────────────────────"

    run_query "
        SELECT
            observation_time,
            ROUND(temp - 273.15, 1) || '°C' as temp,
            humidity || '%' as humidity,
            weather_main,
            ROUND(wind_speed, 1) || ' m/s' as wind
        FROM weather_observations
        ORDER BY observation_time DESC
        LIMIT 10;
    " | while IFS='|' read -r time temp humidity condition wind; do
        printf "%-20s %-12s %-10s %-15s %-12s\n" "$time" "$temp" "$humidity" "$condition" "$wind"
    done

    # ========== SUMMARY ==========
    print_section "Collection Interval Analysis"

    OBSERVATION_GAPS=$(run_query "
        WITH gaps AS (
            SELECT
                EXTRACT(EPOCH FROM (
                    lead(observation_time) OVER (ORDER BY observation_time) - observation_time
                )) / 3600 as hours_between
            FROM weather_observations
            WHERE observation_time > (SELECT MAX(observation_time) FROM weather_observations) - INTERVAL '48 hours'
        )
        SELECT ROUND(AVG(hours_between)::numeric, 1) as avg_hours_between
        FROM gaps
        WHERE hours_between IS NOT NULL;
    ")

    echo "Average Interval (Last 48h): ${OBSERVATION_GAPS} hours"

    print_header "Report Generated: $(date '+%Y-%m-%d %H:%M:%S')"
    echo ""
}

# Run main
main "$@"
