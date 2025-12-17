"""
Airflow DAG for fetching OpenWeatherMap weather data.

This DAG:
1. Fetches weather data from OpenWeatherMap API every 30 minutes
2. Transforms the API response to match the weather_observations table schema
3. Inserts the data into DuckDB

Schedule: Every 30 minutes (48 times per day)
Location: 47.7972° N, 122.2029° W

Note: Weather data alerting and reporting is handled by the separate weather_alerts DAG
"""

from airflow import DAG
from airflow.providers.http.operators.http import SimpleHttpOperator
from airflow.providers.http.hooks.http import HttpHook
from airflow.operators.python import PythonOperator
from airflow.models import Variable
from datetime import datetime, timedelta
import json
import logging
import pytz

logger = logging.getLogger(__name__)

# ============================================================================
# Configuration
# ============================================================================

# Helper function to get API key from connection's extra parameters
def get_openweather_api_key():
    """Retrieve OpenWeather API key from connection's extra parameters."""
    hook = HttpHook(http_conn_id='openweather_api', method='GET')
    connection = hook.get_connection('openweather_api')

    # Parse the extra field (it's a JSON string)
    if connection.extra:
        import json
        extras = json.loads(connection.extra)
        return extras.get('api_key', '')
    return ''

# API Configuration - Get API key from connection's extra parameters
OPENWEATHER_API_KEY = get_openweather_api_key()

# Location coordinates: Seattle, WA
LATITUDE = 47.7972
LONGITUDE = -122.2029

# Default DAG arguments
pacific = pytz.timezone('America/Los_Angeles')
default_args = {
    'owner': 'airflow',
    'depends_on_past': False,
    'start_date': pacific.localize(datetime(2024, 1, 1)),
    'retries': 3,
    'retry_delay': timedelta(minutes=5),
}

# ============================================================================
# DAG Definition
# ============================================================================

dag = DAG(
    'fetch_weather_data',
    default_args=default_args,
    description='Fetch weather data from OpenWeatherMap API and store in DuckDB',
    schedule_interval=Variable.get('fetch_weather_schedule', default_var='*/30 * * * *'),
    catchup=False,
    tags=['weather', 'openweathermap', 'fetch-weather-data'],
)

# ============================================================================
# Task 1: Fetch Weather Data from OpenWeatherMap API
# ============================================================================


def log_api_response(response):
    """Parse and log API response."""
    api_data = json.loads(response.text)
    logger.info('API call successful!')
    logger.info(f'Status Code: {response.status_code}')
    logger.info(f'Response received with {len(api_data)} keys')
    return api_data


fetch_weather_data = SimpleHttpOperator(
    task_id='fetch_weather_data',
    http_conn_id='openweather_api',
    endpoint='data/2.5/weather',
    data={
        'lat': LATITUDE,
        'lon': LONGITUDE,
        'appid': OPENWEATHER_API_KEY,
    },
    method='GET',
    response_filter=log_api_response,
    log_response=True,
    dag=dag,
)

# ============================================================================
# Task 2: Transform API Response to Database Schema
# ============================================================================


def transform_weather_data(**context):
    """
    Transform OpenWeatherMap API response to match weather_observations table schema.

    Converts nested JSON structure to flat SQL insert values.
    """
    # Get API response from previous task via XCom
    api_response = context['ti'].xcom_pull(task_ids='fetch_weather_data')

    if not api_response:
        raise ValueError('No data received from API')

    # Log the raw API response
    logger.info('=' * 80)
    logger.info('OPENWEATHERMAP API RESPONSE')
    logger.info('=' * 80)
    logger.info(json.dumps(api_response, indent=2))
    logger.info('=' * 80)

    # Extract and log key metrics
    location = api_response.get('name', 'Unknown')
    weather = api_response.get('weather', [{}])[0].get('main', 'Unknown')
    temp = api_response.get('main', {}).get('temp', 'N/A')
    humidity = api_response.get('main', {}).get('humidity', 'N/A')

    logger.info(f'Location: {location}')
    logger.info(f'Weather: {weather}')
    logger.info(f'Temperature: {temp}°K')
    logger.info(f'Humidity: {humidity}%')
    logger.info('=' * 80)

    # Extract main weather condition (first item in weather array)
    weather_info = api_response.get('weather', [{}])[0]
    main_info = api_response.get('main', {})
    wind_info = api_response.get('wind', {})
    sys_info = api_response.get('sys', {})

    # Convert Unix timestamp to PostgreSQL timestamp (timezone-aware)
    from datetime import datetime, timezone
    observation_time = datetime.fromtimestamp(
        api_response.get('dt', datetime.now(timezone.utc).timestamp()),
        tz=timezone.utc
    ).isoformat()
    sunrise_time = datetime.fromtimestamp(
        sys_info.get('sunrise', datetime.now(timezone.utc).timestamp()),
        tz=timezone.utc
    ).isoformat() if sys_info.get('sunrise') else None
    sunset_time = datetime.fromtimestamp(
        sys_info.get('sunset', datetime.now(timezone.utc).timestamp()),
        tz=timezone.utc
    ).isoformat() if sys_info.get('sunset') else None

    # Build transformed data dictionary
    transformed_data = {
        'observation_time': observation_time,
        'latitude': api_response.get('coord', {}).get('lat'),
        'longitude': api_response.get('coord', {}).get('lon'),
        'city_id': api_response.get('id'),
        'city_name': api_response.get('name'),
        'country_code': sys_info.get('country'),
        'timezone_offset': api_response.get('timezone'),
        'weather_id': weather_info.get('id'),
        'weather_main': weather_info.get('main'),
        'weather_description': weather_info.get('description'),
        'weather_icon': weather_info.get('icon'),
        'temp': main_info.get('temp'),
        'feels_like': main_info.get('feels_like'),
        'temp_min': main_info.get('temp_min'),
        'temp_max': main_info.get('temp_max'),
        'pressure': main_info.get('pressure'),
        'humidity': main_info.get('humidity'),
        'sea_level': main_info.get('sea_level'),
        'grnd_level': main_info.get('grnd_level'),
        'wind_speed': wind_info.get('speed'),
        'wind_deg': wind_info.get('deg'),
        'wind_gust': wind_info.get('gust'),
        'visibility': api_response.get('visibility'),
        'cloudiness': api_response.get('clouds', {}).get('all'),
        'rain_1h': api_response.get('rain', {}).get('1h'),
        'snow_1h': api_response.get('snow', {}).get('1h'),
        'sunrise': sunrise_time,
        'sunset': sunset_time,
    }

    logger.info(f'Transformed data: {json.dumps(transformed_data, indent=2)}')

    # Push transformed data to XCom for next task
    context['ti'].xcom_push(key='weather_data', value=transformed_data)

    return transformed_data


transform_data = PythonOperator(
    task_id='transform_weather_data',
    python_callable=transform_weather_data,
    dag=dag,
)

# ============================================================================
# Task 3: Insert Transformed Data into DuckDB
# ============================================================================


def generate_insert_sql(**context):
    """Generate SQL INSERT statement from transformed weather data."""

    # Get transformed data from previous task
    weather_data = context['ti'].xcom_pull(
        task_ids='transform_weather_data',
        key='weather_data'
    )

    if not weather_data:
        raise ValueError('No transformed data available')

    # Build SQL INSERT statement
    columns = [
        'observation_time', 'latitude', 'longitude', 'city_id', 'city_name',
        'country_code', 'timezone_offset', 'weather_id', 'weather_main',
        'weather_description', 'weather_icon', 'temp', 'feels_like',
        'temp_min', 'temp_max', 'pressure', 'humidity', 'sea_level',
        'grnd_level', 'wind_speed', 'wind_deg', 'wind_gust', 'visibility',
        'cloudiness', 'rain_1h', 'snow_1h', 'sunrise', 'sunset'
    ]

    # Build values - handle None values and string escaping
    values = []
    for col in columns:
        val = weather_data.get(col)
        if val is None:
            values.append('NULL')
        elif isinstance(val, str):
            # Escape single quotes in strings
            escaped = val.replace("'", "''")
            values.append(f"'{escaped}'")
        elif isinstance(val, (int, float)):
            values.append(str(val))
        else:
            values.append(f"'{val}'")

    sql = f"""
    INSERT INTO weather_observations (
        {', '.join(columns)}
    ) VALUES (
        {', '.join(values)}
    );
    """

    logger.info(f'Insert SQL: {sql}')

    return sql


def insert_weather_data(**context):
    """Execute dynamic SQL to insert weather data into DuckDB."""
    from airflow.providers.postgres.hooks.postgres import PostgresHook

    # Generate SQL
    sql = generate_insert_sql(**context)

    # Execute SQL
    hook = PostgresHook(postgres_conn_id='duckdb_default')
    hook.run(sql, autocommit=True)

    logger.info('Successfully inserted weather data into DuckDB')


insert_data = PythonOperator(
    task_id='insert_weather_data',
    python_callable=insert_weather_data,
    dag=dag,
)

# ============================================================================
# Task Dependencies
# ============================================================================

fetch_weather_data >> transform_data >> insert_data

