# OpenWeatherMap Weather Data DAG

Airflow DAG for fetching real-time weather data from OpenWeatherMap API and storing it in DuckDB.

## Overview

This DAG:
1. **Fetches** weather data from OpenWeatherMap API every 4 hours
2. **Transforms** the API response to match the DuckDB weather_observations table schema
3. **Inserts** the data into DuckDB
4. **Sends SMS alerts** when extreme conditions detected (freezing, heat, high winds)
5. **Broadcasts weather stats** to configured phone numbers via SMS

**Default Location**: Seattle, WA (47.7972° N, 122.2029° W)
**Schedule**: Every 4 hours (8 times per day at 00:00, 04:00, 08:00, 12:00, 16:00, 20:00)

**Features**:
- ✅ Temperature unit preference (Fahrenheit/Celsius)
- ✅ Wind speed unit preference (MPH/KPH)
- ✅ Email-to-SMS alerting via Gmail
- ✅ Automatic alert thresholds based on unit preference
- ✅ Broadcast weather statistics to multiple recipients

## Prerequisites

1. **Airflow running** with the docker compose setup
2. **DuckDB service** running with weather_observations table created (via OpenTofu)
3. **OpenWeatherMap API Key** - Get free at [OpenWeatherMap](https://openweathermap.org/api)
4. **Airflow Connections** configured (see Setup section)

## Setup

### Step 1: Set OpenWeatherMap API Key

Set the API key as an Airflow Variable. Choose one method:

**Method 1: Via Airflow Web UI**
1. Go to http://localhost:8080
2. Navigate to Admin → Variables
3. Click "+" to create new variable
4. Set:
   - **Key**: `openweather_api_key`
   - **Value**: `YOUR_ACTUAL_API_KEY`
5. Click Save

**Method 2: Via Command Line**
```bash
docker exec -it airflow-webserver-1 airflow variables set openweather_api_key "YOUR_ACTUAL_API_KEY"
```

**Method 3: Via Environment Variable**
```bash
export AIRFLOW_VAR_OPENWEATHER_API_KEY="YOUR_ACTUAL_API_KEY"
```

### Step 2: Create OpenWeatherMap HTTP Connection

1. Go to Airflow Web UI: http://localhost:8080
2. Navigate to Admin → Connections
3. Click "+" to create new connection
4. Fill in:
   - **Connection ID**: `openweather_api`
   - **Connection Type**: HTTP
   - **Host**: `https://api.openweathermap.org`
   - Leave other fields as default
5. Click Save

### Step 3: Verify DuckDB Connection

Ensure the DuckDB connection is configured (from previous setup):
- **Connection ID**: `duckdb_connection`
- **Type**: PostgreSQL
- **Host**: `duckdb`
- **Port**: `5432`
- **Database**: `myduck`
- **User**: `postgres`
- **Password**: `duckdb`

### Step 4: Verify weather_observations Table

Ensure the table exists in DuckDB:
```bash
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck -c "\dt weather_observations"
```

Should show:
```
           List of relations
 Schema |        Name        | Type  |  Owner
--------+--------------------+-------+---------
 public | weather_observations | table | postgres
```

### Step 5: Configure SMS Alerts (Optional)

To enable SMS weather alerts and broadcast, see [SMS Alerts Setup Guide](../../docs/sms-alerts-setup.md).

Quick setup (2 minutes):
```bash
# Set SMS recipients
airflow variables set weather_sms_recipients '[
  {"phone": "2025551234", "provider": "verizon"},
  {"phone": "5551234567", "provider": "tmobile"}
]'

# Set preferences (optional)
airflow variables set weather_temperature_unit "fahrenheit"
airflow variables set weather_wind_speed_unit "mph"
```

No Gmail or other credentials needed! Uses Airflow's built-in email.

## DAG Structure

### Task 1: fetch_weather_data
- **Operator**: SimpleHttpOperator
- **Action**: Makes HTTP GET request to OpenWeatherMap API
- **Output**: Raw JSON weather data via XCom

**API Call**:
```
GET https://api.openweathermap.org/data/2.5/weather?lat=47.7972&lon=-122.2029&appid={API_KEY}
```

### Task 2: transform_weather_data
- **Operator**: PythonOperator
- **Action**: Transforms nested JSON to flat dictionary matching database schema
- **Handles**:
  - Unix timestamp conversion to ISO format
  - Extraction of first weather condition from array
  - Flattening of nested objects (main, wind, sys, etc.)
  - Null value handling
- **Output**: Transformed data via XCom

### Task 3: insert_weather_data
- **Operator**: PythonOperator
- **Action**: Generates and executes SQL INSERT statement
- **Database**: DuckDB (via duckdb_connection)
- **Table**: weather_observations

### Task 4: send_alert_sms
- **Operator**: PythonOperator
- **Action**: Sends SMS alerts when extreme conditions detected
- **Triggers**:
  - **Cold Alert**: Temperature < 32°F (0°C)
  - **Heat Alert**: Temperature > 104°F (40°C)
  - **Wind Alert**: Wind speed > 50 mph (kph)
- **Method**: Email-to-SMS gateway via Gmail
- **Recipients**: Configured via `weather_sms_recipients` variable

### Task 5: broadcast_weather_stats
- **Operator**: PythonOperator
- **Action**: Broadcasts weather statistics to configured recipients
- **Data Included**:
  - Current temperature
  - 48-hour average, minimum, and maximum temperatures
  - Average wind speed
  - Total rainfall in last 4 hours
- **Method**: Email-to-SMS gateway via Gmail
- **Recipients**: Configured via `weather_sms_recipients` variable
- **Units**: Respects `weather_temperature_unit` and `weather_wind_speed_unit` preferences

## Configuration

### Default Coordinates
Location is hardcoded as Seattle, WA:
```python
LATITUDE = 47.7972
LONGITUDE = -122.2029
```

To change location, modify `weather_dag.py`:
```python
LATITUDE = YOUR_LAT
LONGITUDE = YOUR_LON
```

### API Key
Set via Airflow Variable `openweather_api_key` (see Setup section).

### Schedule
Every 4 hours (8 times per day):
```python
schedule_interval='0 */4 * * *'
```

To change, modify in `weather_dag.py`:
- `0 */2 * * *` - Every 2 hours
- `0 */6 * * *` - Every 6 hours
- `0 0 * * *` - Daily at midnight

### Temperature Unit Preference
Set via Airflow Variable `weather_temperature_unit`:
- `fahrenheit` (default) - Shows 72°F
- `celsius` - Shows 22°C

Alert thresholds adjust automatically based on this setting.

```bash
airflow variables set weather_temperature_unit "fahrenheit"
```

### Wind Speed Unit Preference
Set via Airflow Variable `weather_wind_speed_unit`:
- `mph` (default) - Miles per hour
- `kph` - Kilometers per hour

```bash
airflow variables set weather_wind_speed_unit "mph"
```

### SMS Recipients and Alerts
Configure SMS recipients. See [SMS Alerts Setup Guide](../../docs/sms-alerts-setup.md).

```bash
airflow variables set weather_sms_recipients '[
  {"phone": "2025551234", "provider": "verizon"},
  {"phone": "5551234567", "provider": "tmobile"}
]'
```

**No Gmail or credentials needed!** Uses Airflow's built-in email.

## Running the DAG

### Enable the DAG

The DAG is automatically available in Airflow once the file is detected.

1. Go to Airflow Web UI: http://localhost:8080
2. Search for "fetch_weather_data" DAG
3. Toggle the DAG ON (switch in the left column)

### Manual Test Run

To test without waiting for the schedule:

**Method 1: Via Web UI**
1. Open the DAG "fetch_weather_data"
2. Click "Trigger DAG" button
3. Keep default parameters
4. Click "Trigger"

**Method 2: Via CLI**
```bash
docker exec -it airflow-scheduler-1 airflow dags test fetch_weather_data 2024-01-01
```

### Monitor Execution

1. Go to DAG detail page
2. Check "Grid" or "Tree" view to see task execution
3. Click on individual tasks to see:
   - Task logs
   - XCom values
   - Task duration
   - Retry information

## Verifying Data in DuckDB

### Check Inserted Records

```bash
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck -c "SELECT * FROM weather_observations ORDER BY observation_time DESC LIMIT 10;"
```

### Query Examples

**Latest weather observation**:
```sql
SELECT
    observation_time,
    city_name,
    weather_main,
    temp,
    humidity,
    wind_speed
FROM weather_observations
ORDER BY observation_time DESC
LIMIT 1;
```

**Weather in last 24 hours**:
```sql
SELECT
    observation_time,
    weather_main,
    temp,
    humidity
FROM weather_observations
WHERE observation_time > NOW() - INTERVAL '24 hours'
ORDER BY observation_time DESC;
```

**Average temperature by weather condition**:
```sql
SELECT
    weather_main,
    COUNT(*) as occurrences,
    ROUND(AVG(temp)::numeric, 2) as avg_temp
FROM weather_observations
GROUP BY weather_main
ORDER BY occurrences DESC;
```

## Troubleshooting

### DAG Not Appearing

1. Verify file location: `dags/fetch-weather-data/weather_dag.py`
2. Check DAG file syntax:
   ```bash
   cd dags/fetch-weather-data
   python -m py_compile weather_dag.py
   ```
3. Reload DAGs in Airflow: Admin → DAGs → Parse all DAGs

### "API Key not found" Error

1. Verify variable is set: `airflow variables get openweather_api_key`
2. Check variable value is not empty
3. Verify variable key is exactly: `openweather_api_key`

### "Connection openweather_api not found"

1. Go to Admin → Connections
2. Verify connection exists with ID: `openweather_api`
3. Verify Host is: `https://api.openweathermap.org`

### "Connection to duckdb_connection failed"

1. Verify DuckDB service is running: `docker compose ps`
2. Verify duckdb_connection exists in Airflow
3. Test connection from CLI:
   ```bash
   PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck -c "SELECT 1"
   ```

### "Database myduck does not exist"

1. Verify you created the weather_observations table (via OpenTofu)
2. Check DuckDB database name:
   ```bash
   PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -c "SELECT datname FROM pg_database;"
   ```

### Task Failures in Airflow UI

1. Click on failed task
2. Go to "Logs" tab
3. Scroll to bottom to see error message
4. Common issues:
   - API key invalid → Check OpenWeatherMap Variable
   - Network error → Check internet connection
   - Database error → Verify DuckDB connection and table exists

## Data Schema

The DAG inserts the following columns into `weather_observations`:

| Column | Type | Source |
|--------|------|--------|
| observation_id | BIGINT | Auto-incremented |
| observation_time | TIMESTAMP | API `dt` field |
| latitude | DOUBLE | API `coord.lat` |
| longitude | DOUBLE | API `coord.lon` |
| city_id | INTEGER | API `id` |
| city_name | VARCHAR | API `name` |
| country_code | VARCHAR | API `sys.country` |
| timezone_offset | INTEGER | API `timezone` |
| weather_id | INTEGER | API `weather[0].id` |
| weather_main | VARCHAR | API `weather[0].main` |
| weather_description | VARCHAR | API `weather[0].description` |
| weather_icon | VARCHAR | API `weather[0].icon` |
| temp | DOUBLE | API `main.temp` (Kelvin) |
| feels_like | DOUBLE | API `main.feels_like` |
| temp_min | DOUBLE | API `main.temp_min` |
| temp_max | DOUBLE | API `main.temp_max` |
| pressure | INTEGER | API `main.pressure` (hPa) |
| humidity | INTEGER | API `main.humidity` (%) |
| sea_level | INTEGER | API `main.sea_level` |
| grnd_level | INTEGER | API `main.grnd_level` |
| wind_speed | DOUBLE | API `wind.speed` (m/s) |
| wind_deg | INTEGER | API `wind.deg` (degrees) |
| wind_gust | DOUBLE | API `wind.gust` |
| visibility | INTEGER | API `visibility` (meters) |
| cloudiness | INTEGER | API `clouds.all` (%) |
| rain_1h | DOUBLE | API `rain.1h` (mm) |
| snow_1h | DOUBLE | API `snow.1h` (mm) |
| sunrise | TIMESTAMP | API `sys.sunrise` |
| sunset | TIMESTAMP | API `sys.sunset` |
| created_at | TIMESTAMP | Auto-set on insert |

## Extending the DAG

### Change Location

Edit `weather_dag.py`:
```python
LATITUDE = 37.7749  # San Francisco
LONGITUDE = -122.4194
```

### Add Multiple Locations

Create additional tasks or modify the DAG to iterate:
```python
locations = {
    'seattle': (47.7972, -122.2029),
    'portland': (45.5152, -122.6784),
    'san_francisco': (37.7749, -122.4194),
}
```

### Change Schedule

Edit `weather_dag.py`:
```python
schedule_interval='0 */6 * * *'  # Every 6 hours
```

### Add Data Validation

Add a validation task after transform:
```python
validate_data = PythonOperator(
    task_id='validate_weather_data',
    python_callable=validate_weather_data,
    dag=dag,
)

fetch_weather_data >> transform_data >> validate_data >> insert_data
```

## References

- [OpenWeatherMap API Documentation](https://openweathermap.org/api)
- [Airflow SimpleHttpOperator](https://airflow.apache.org/docs/apache-airflow-providers-http/stable/operators.html#simplehttpoperator)
- [Airflow PostgreSQL Provider](https://airflow.apache.org/docs/apache-airflow-providers-postgres/stable/)
- [DuckDB Documentation](https://duckdb.org/)
- [Airflow Variables](https://airflow.apache.org/docs/apache-airflow/stable/concepts/variables.html)
- [Airflow XCom](https://airflow.apache.org/docs/apache-airflow/stable/concepts/xcoms.html)
