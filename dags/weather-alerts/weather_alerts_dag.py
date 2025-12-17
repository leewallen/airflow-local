"""
Airflow DAG for unified weather alerts.

This consolidated DAG:
1. Queries the last 14 days of weather observations from DuckDB
2. Analyzes weather conditions for extreme alerts (Slack) and regular alerts (Hue)
3. Sends text alerts to Slack when extreme conditions are detected
4. Flashes Philips Hue lights when any weather conditions require visual alerts

Alert Types and Colors:
- Slack Extreme Alerts:
  - Cold: Temperature < 32°F
  - Heat: Temperature > 104°F
  - Wind: Wind speed > 50 mph

- Hue Light Alerts:
  - Rain (Blue): When rain detected in last hour (rain_1h > 0)
  - Snow (Purple): When snow detected in last hour (snow_1h > 0)
  - Heat (Red): When temperature > 95°F
  - Air Quality (Yellow): When air quality index is unhealthy

Schedule: 9 AM, 12 PM, 3 PM, 6 PM Pacific Time
"""

from airflow import DAG
from airflow.operators.python import PythonOperator
from airflow.hooks.postgres_hook import PostgresHook
from airflow.models import Variable
from datetime import datetime, timedelta
import logging
import sys
import pytz

# Add common modules to path
sys.path.insert(0, '/Users/leewallen/repos/leewallen/airflow-local/dags')

from common.hue_notifications import HueNotifier
from common.slack_notifications import SlackNotifier, send_slack_alert, send_slack_report
from common.weather_visualizations import generate_all_weather_charts

logger = logging.getLogger(__name__)

# ============================================================================
# Configuration
# ============================================================================

pacific = pytz.timezone('America/Los_Angeles')
default_args = {
    'owner': 'airflow',
    'depends_on_past': False,
    'start_date': pacific.localize(datetime(2024, 1, 1)),
    'retries': 2,
    'retry_delay': timedelta(minutes=5),
}

# Get Slack webhook URL
SLACK_WEBHOOK_URL = Variable.get('slack_webhook_url', default_var='')

# Temperature and wind speed units (from Airflow Variables)
TEMPERATURE_UNIT = Variable.get('weather_temperature_unit', default_var='fahrenheit')
WIND_SPEED_UNIT = Variable.get('weather_wind_speed_unit', default_var='mph')

# Location for reports
LOCATION = 'Seattle, WA'
LATITUDE = 47.7972
LONGITUDE = -122.2029

# ============================================================================
# DAG Definition
# ============================================================================

dag = DAG(
    'weather_alerts',
    default_args=default_args,
    description='Unified weather alerts for Slack and Philips Hue lights',
    schedule_interval='0 9,12,15,18 * * *',  # 9 AM, 12 PM, 3 PM, 6 PM Pacific Time
    catchup=False,
    tags=['weather', 'alerts', 'slack', 'philips-hue'],
)

# ============================================================================
# Helper Functions for Unit Conversion
# ============================================================================

def kelvin_to_celsius(kelvin):
    """Convert Kelvin to Celsius."""
    if kelvin is None:
        return None
    return float(kelvin) - 273.15


def kelvin_to_fahrenheit(kelvin):
    """Convert Kelvin to Fahrenheit."""
    if kelvin is None:
        return None
    celsius = kelvin_to_celsius(kelvin)
    return (celsius * 9/5) + 32


def mps_to_mph(mps):
    """Convert meters per second to miles per hour."""
    if mps is None:
        return None
    return float(mps) * 2.237


def mps_to_kph(mps):
    """Convert meters per second to kilometers per hour."""
    if mps is None:
        return None
    return float(mps) * 3.6


def get_temperature_value(kelvin):
    """Get temperature in configured unit."""
    if TEMPERATURE_UNIT.lower() == 'celsius':
        return round(kelvin_to_celsius(kelvin), 1)
    return round(kelvin_to_fahrenheit(kelvin), 1)


def get_temperature_unit_symbol():
    """Get temperature unit symbol."""
    return '°C' if TEMPERATURE_UNIT.lower() == 'celsius' else '°F'


def get_wind_speed_value(mps):
    """Get wind speed in configured unit."""
    if WIND_SPEED_UNIT.lower() == 'kph':
        return round(mps_to_kph(mps), 1)
    return round(mps_to_mph(mps), 1)


def get_wind_speed_unit_symbol():
    """Get wind speed unit symbol."""
    return 'km/h' if WIND_SPEED_UNIT.lower() == 'kph' else 'mph'


# ============================================================================
# Task Functions
# ============================================================================

def determine_extreme_alerts_from_api(**context):
    """
    Query the API response to determine extreme weather alerts for Slack.

    This task is triggered when fetch_weather_data completes, allowing us to
    analyze extreme conditions independently from regular weather alerts.
    """
    # Query DuckDB for the latest observation (which was just inserted by fetch_weather_data)
    try:
        hook = PostgresHook(postgres_conn_id='duckdb_default')
        connection = hook.get_conn()
        cursor = connection.cursor()

        query = """
        SELECT
            temp,
            wind_speed,
            weather_main,
            city_name
        FROM weather_observations
        ORDER BY observation_time DESC
        LIMIT 1
        """

        cursor.execute(query)
        result = cursor.fetchone()
        cursor.close()
        connection.close()

        if not result:
            logger.warning('No weather data available for extreme alert check')
            context['task_instance'].xcom_push(key='extreme_alerts', value=None)
            return

        temp_k = result[0]
        wind_speed_mps = result[1]
        condition = result[2]
        location = result[3]

        if temp_k is None:
            logger.warning('No temperature data available')
            context['task_instance'].xcom_push(key='extreme_alerts', value=None)
            return

        # Convert to configured units
        temp = get_temperature_value(temp_k)
        temp_unit = get_temperature_unit_symbol()
        wind_speed = get_wind_speed_value(wind_speed_mps)
        wind_unit = get_wind_speed_unit_symbol()

        # Check for extreme conditions (Slack alerts)
        alerts = []

        # Check for extreme cold
        if TEMPERATURE_UNIT.lower() == 'celsius' and temp < 0:
            alerts.append('❄️ COLD ALERT: Freezing conditions!')
        elif TEMPERATURE_UNIT.lower() == 'fahrenheit' and temp < 32:
            alerts.append('❄️ COLD ALERT: Freezing conditions!')

        # Check for extreme heat
        if TEMPERATURE_UNIT.lower() == 'celsius' and temp > 40:
            alerts.append('🔥 HEAT ALERT: Extreme heat!')
        elif TEMPERATURE_UNIT.lower() == 'fahrenheit' and temp > 104:
            alerts.append('🔥 HEAT ALERT: Extreme heat!')

        # Check for high winds
        if wind_speed > 50:
            alerts.append('🌪️ WIND ALERT: High winds!')

        # Prepare extreme alert data for Slack
        alert_data = {
            'has_alerts': len(alerts) > 0,
            'alerts': alerts,
            'location': location,
            'temperature': temp,
            'temp_unit': temp_unit,
            'wind_speed': wind_speed,
            'wind_unit': wind_unit,
            'condition': condition,
        } if alerts else None

        context['task_instance'].xcom_push(key='extreme_alerts', value=alert_data)

        if alerts:
            logger.info(f'Extreme weather conditions detected: {", ".join(alerts)}')
        else:
            logger.info('No extreme conditions detected')

    except Exception as e:
        logger.error(f'Error checking extreme alerts: {e}')
        context['task_instance'].xcom_push(key='extreme_alerts', value=None)


def send_slack_weather_alert(**context):
    """Send Slack alert message if extreme weather conditions were detected."""
    if not SLACK_WEBHOOK_URL:
        logger.info('Slack webhook not configured, skipping alert message')
        return

    alert_data = context['task_instance'].xcom_pull(
        task_ids='determine_extreme_alerts',
        key='extreme_alerts'
    )

    if not alert_data:
        logger.info('No extreme weather alerts to send to Slack')
        return

    # Send Slack alert with prepared data
    send_slack_alert(
        location=alert_data['location'],
        alerts=alert_data['alerts'],
        temperature=alert_data['temperature'],
        temp_unit=alert_data['temp_unit'],
        wind_speed=alert_data['wind_speed'],
        wind_unit=alert_data['wind_unit'],
        condition=alert_data['condition'],
        webhook_url=SLACK_WEBHOOK_URL
    )
    logger.info('✓ Extreme weather alert sent to Slack')


def send_weather_report(**context):
    """Send weather statistics report to Slack."""
    if not SLACK_WEBHOOK_URL:
        logger.info('Slack webhook not configured, skipping report')
        return

    try:
        hook = PostgresHook(postgres_conn_id='duckdb_default')

        # 48-hour query
        query_48h = """
        SELECT
            ROUND(AVG(temp)::numeric, 2) as avg_temp,
            ROUND(MIN(temp)::numeric, 2) as min_temp,
            ROUND(MAX(temp)::numeric, 2) as max_temp,
            (SELECT temp FROM weather_observations ORDER BY observation_time DESC LIMIT 1) as current_temp,
            ROUND(AVG(wind_speed)::numeric, 2) as avg_wind,
            COALESCE(ROUND(SUM(rain_1h)::numeric, 2), 0) as total_rain_4h,
            COUNT(*) as observation_count
        FROM weather_observations
        WHERE observation_time >= NOW() - INTERVAL '48 hours';
        """

        # 14-day query
        query_14d = """
        SELECT
            ROUND(AVG(temp)::numeric, 2) as avg_temp,
            ROUND(MIN(temp)::numeric, 2) as min_temp,
            ROUND(MAX(temp)::numeric, 2) as max_temp,
            COUNT(*) as observation_count
        FROM weather_observations
        WHERE observation_time >= NOW() - INTERVAL '14 days';
        """

        # Weather condition query (for emoji determination)
        query_conditions = """
        SELECT
            weather_main,
            ROUND(AVG(cloudiness)::numeric, 0) as avg_cloudiness,
            COUNT(*) as condition_count
        FROM weather_observations
        WHERE observation_time >= NOW() - INTERVAL '48 hours'
          AND weather_main IS NOT NULL
        GROUP BY weather_main
        ORDER BY condition_count DESC
        LIMIT 1;
        """

        results_48h = hook.get_records(query_48h)
        results_14d = hook.get_records(query_14d)
        results_conditions = hook.get_records(query_conditions)

        if not results_48h:
            logger.warning('No weather data available for report')
            return

        row_48h = results_48h[0]
        avg_temp_k = row_48h[0]
        min_temp_k = row_48h[1]
        max_temp_k = row_48h[2]
        current_temp_k = row_48h[3]
        avg_wind_mps = row_48h[4]
        total_rain = row_48h[5]
        observation_count = row_48h[6]

        # Extract 14-day data
        days_of_data = None
        avg_temp_14d_k = None
        min_temp_14d_k = None
        max_temp_14d_k = None

        if results_14d:
            row_14d = results_14d[0]
            avg_temp_14d_k = row_14d[0]
            min_temp_14d_k = row_14d[1]
            max_temp_14d_k = row_14d[2]
            observation_count_14d = row_14d[3]

            # Calculate approximate days of data (assuming observations every 4 hours = 6 per day)
            if observation_count_14d:
                days_of_data = round(observation_count_14d / 6, 1)

        # Convert to configured units
        temp_unit = get_temperature_unit_symbol()
        wind_unit = get_wind_speed_unit_symbol()

        if current_temp_k:
            current_temp = get_temperature_value(current_temp_k)
        else:
            current_temp = 0

        avg_temp = get_temperature_value(avg_temp_k) if avg_temp_k else 0
        min_temp = get_temperature_value(min_temp_k) if min_temp_k else 0
        max_temp = get_temperature_value(max_temp_k) if max_temp_k else 0
        avg_wind = get_wind_speed_value(avg_wind_mps) if avg_wind_mps else 0

        # Convert 14-day temps
        avg_temp_14d = get_temperature_value(avg_temp_14d_k) if avg_temp_14d_k else None
        min_temp_14d = get_temperature_value(min_temp_14d_k) if min_temp_14d_k else None
        max_temp_14d = get_temperature_value(max_temp_14d_k) if max_temp_14d_k else None

        # Extract weather condition data
        predominant_weather = None
        avg_cloudiness = None

        if results_conditions and results_conditions[0]:
            row_conditions = results_conditions[0]
            predominant_weather = row_conditions[0]
            avg_cloudiness = row_conditions[1] if row_conditions[1] else 0

        # Send Slack report
        send_slack_report(
            location=LOCATION,
            avg_temp=avg_temp,
            min_temp=min_temp,
            max_temp=max_temp,
            current_temp=current_temp,
            temp_unit=temp_unit,
            avg_wind=avg_wind,
            wind_unit=wind_unit,
            total_rain=total_rain,
            observation_count=observation_count,
            avg_temp_14d=avg_temp_14d,
            min_temp_14d=min_temp_14d,
            max_temp_14d=max_temp_14d,
            days_of_data=days_of_data,
            predominant_weather=predominant_weather,
            avg_cloudiness=avg_cloudiness,
            webhook_url=SLACK_WEBHOOK_URL
        )
        logger.info('✓ Weather report sent to Slack')

    except Exception as e:
        logger.error(f'Error sending weather report: {e}')

def query_14day_weather(**context):
    """
    Query the last 14 days of weather observations from DuckDB.

    Returns:
        Dictionary with weather data aggregated from the last 14 days
    """
    try:
        hook = PostgresHook(postgres_conn_id='duckdb_default')
        connection = hook.get_conn()
        cursor = connection.cursor()

        # Query last 14 days of observations
        query = """
        SELECT
            observation_time,
            city_name,
            weather_main,
            weather_description,
            temp,
            feels_like,
            temp_min,
            temp_max,
            pressure,
            humidity,
            wind_speed,
            wind_deg,
            wind_gust,
            cloudiness,
            rain_1h,
            snow_1h,
            visibility,
            sunrise,
            sunset,
            created_at
        FROM weather_observations
        WHERE observation_time >= NOW() - INTERVAL '14 days'
        ORDER BY observation_time DESC
        """

        cursor.execute(query)
        results = cursor.fetchall()
        cursor.close()
        connection.close()

        if not results:
            logger.warning('No weather data found in the last 14 days')
            context['task_instance'].xcom_push(key='weather_data_14day', value=None)
            return None

        # Convert tuples to dictionaries using column names
        column_names = [
            'observation_time', 'city_name', 'weather_main', 'weather_description',
            'temp', 'feels_like', 'temp_min', 'temp_max', 'pressure', 'humidity',
            'wind_speed', 'wind_deg', 'wind_gust', 'cloudiness', 'rain_1h',
            'snow_1h', 'visibility', 'sunrise', 'sunset', 'created_at'
        ]

        weather_data_list = [dict(zip(column_names, row)) for row in results]

        logger.info(f'Retrieved {len(weather_data_list)} observations from the last 14 days')
        logger.info(f'Date range: {weather_data_list[-1]["observation_time"]} to {weather_data_list[0]["observation_time"]}')

        # Push to XCom for downstream tasks
        context['task_instance'].xcom_push(key='weather_data_14day', value=weather_data_list)
        return weather_data_list

    except Exception as e:
        logger.error(f'Error querying 14-day weather data: {e}')
        context['task_instance'].xcom_push(key='weather_data_14day', value=None)
        return None


def analyze_weather_alerts(**context):
    """
    Analyze 14 days of weather data to determine both extreme alerts (Slack)
    and regular weather alerts (Hue).

    Returns:
        Dictionary with extreme_alerts and hue_alerts data
    """
    # Get 14-day weather data from XCom
    weather_data_list = context['task_instance'].xcom_pull(
        task_ids='query_14day_weather',
        key='weather_data_14day'
    )

    if not weather_data_list:
        logger.warning('No weather data available for alert analysis')
        context['task_instance'].xcom_push(key='alert_analysis', value={
            'extreme_alerts': None,
            'hue_alerts': []
        })
        return

    # Analyze for extreme alerts (Slack) using latest observation
    latest = weather_data_list[0]
    temp_k = latest.get('temp')
    wind_speed_mps = latest.get('wind_speed')
    condition = latest.get('weather_main', 'Unknown')
    location = latest.get('city_name', 'Unknown')

    if temp_k is None:
        logger.warning('No temperature data available')
        context['task_instance'].xcom_push(key='alert_analysis', value={
            'extreme_alerts': None,
            'hue_alerts': []
        })
        return

    # Convert to configured units
    temp = get_temperature_value(temp_k)
    temp_unit = get_temperature_unit_symbol()
    wind_speed = get_wind_speed_value(wind_speed_mps)
    wind_unit = get_wind_speed_unit_symbol()

    # Check for extreme conditions (Slack alerts)
    extreme_alerts = []

    # Check for extreme cold
    if TEMPERATURE_UNIT.lower() == 'celsius' and temp < 0:
        extreme_alerts.append('❄️ COLD ALERT: Freezing conditions!')
    elif TEMPERATURE_UNIT.lower() == 'fahrenheit' and temp < 32:
        extreme_alerts.append('❄️ COLD ALERT: Freezing conditions!')

    # Check for extreme heat
    if TEMPERATURE_UNIT.lower() == 'celsius' and temp > 40:
        extreme_alerts.append('🔥 HEAT ALERT: Extreme heat!')
    elif TEMPERATURE_UNIT.lower() == 'fahrenheit' and temp > 104:
        extreme_alerts.append('🔥 HEAT ALERT: Extreme heat!')

    # Check for high winds
    if wind_speed > 50:
        extreme_alerts.append('🌪️ WIND ALERT: High winds!')

    # Prepare extreme alert data for Slack
    extreme_alert_data = {
        'has_alerts': len(extreme_alerts) > 0,
        'alerts': extreme_alerts,
        'location': location,
        'temperature': temp,
        'temp_unit': temp_unit,
        'wind_speed': wind_speed,
        'wind_unit': wind_unit,
        'condition': condition,
    } if extreme_alerts else None

    # Analyze for regular Hue alerts (latest observation + recent conditions)
    rain_1h = latest.get('rain_1h')
    snow_1h = latest.get('snow_1h')

    hue_alerts = []

    # Check Rain Alert: rain_1h > 0
    if rain_1h and rain_1h > 0:
        hue_alerts.append('rain')
        logger.info(f'  ✓ RAIN ALERT: {rain_1h:.2f} mm of rain detected')
    else:
        logger.info('  ✗ No rain detected')

    # Check Snow Alert: snow_1h > 0
    if snow_1h and snow_1h > 0:
        hue_alerts.append('snow')
        logger.info(f'  ✓ SNOW ALERT: {snow_1h:.2f} mm of snow detected')
    else:
        logger.info('  ✗ No snow detected')

    # Check Heat Alert: temperature > 95°F
    if TEMPERATURE_UNIT.lower() == 'fahrenheit' and temp > 95:
        hue_alerts.append('heat')
        logger.info(f'  ✓ HEAT ALERT: {temp:.1f}°F (threshold: 95°F)')
    elif TEMPERATURE_UNIT.lower() == 'celsius' and temp > 35:
        hue_alerts.append('heat')
        logger.info(f'  ✓ HEAT ALERT: {temp:.1f}°C (threshold: 35°C)')
    else:
        temp_display = f'{temp:.1f}' if temp else 'N/A'
        threshold = '95°F' if TEMPERATURE_UNIT.lower() == 'fahrenheit' else '35°C'
        logger.info(f'  ✗ Temperature normal: {temp_display}{temp_unit} (threshold: {threshold})')

    if hue_alerts:
        logger.info(f'Active Hue Alerts: {", ".join(hue_alerts).upper()}')
    else:
        logger.info('No Hue light alerts triggered')

    # Push analysis results to XCom
    analysis_result = {
        'extreme_alerts': extreme_alert_data,
        'hue_alerts': hue_alerts
    }

    context['task_instance'].xcom_push(key='alert_analysis', value=analysis_result)
    logger.info(f'Weather analysis complete. Extreme alerts: {len(extreme_alerts)}, Hue alerts: {len(hue_alerts)}')

    return analysis_result


def send_unified_alerts(**context):
    """
    Send unified alerts to both Slack (for extreme conditions) and Hue lights
    (for weather conditions).

    This consolidated task handles both notification channels based on the
    alert analysis from the previous task.
    """
    # Get alert analysis from XCom
    alert_analysis = context['task_instance'].xcom_pull(
        task_ids='analyze_weather_alerts',
        key='alert_analysis'
    )

    if not alert_analysis:
        logger.warning('No alert analysis available')
        return

    extreme_alert_data = alert_analysis.get('extreme_alerts')
    hue_alerts = alert_analysis.get('hue_alerts', [])

    # Send Slack alert if extreme conditions exist
    if extreme_alert_data and SLACK_WEBHOOK_URL:
        try:
            slack = SlackNotifier(webhook_url=SLACK_WEBHOOK_URL)
            slack.send_weather_alert(
                location=extreme_alert_data['location'],
                alerts=extreme_alert_data['alerts'],
                temperature=extreme_alert_data['temperature'],
                temp_unit=extreme_alert_data['temp_unit'],
                wind_speed=extreme_alert_data['wind_speed'],
                wind_unit=extreme_alert_data['wind_unit'],
                condition=extreme_alert_data['condition']
            )
            logger.info('✓ Extreme weather alert sent to Slack')
        except Exception as e:
            logger.error(f'Failed to send Slack alert: {e}')
    else:
        if not extreme_alert_data:
            logger.info('No extreme weather alerts to send to Slack')
        elif not SLACK_WEBHOOK_URL:
            logger.warning('Slack webhook not configured, skipping Slack alert')

    # Flash Hue lights if weather alerts exist
    if hue_alerts:
        try:
            logger.info(f'Initiating Hue light flash for alerts: {", ".join(hue_alerts).upper()}')

            # Initialize Hue notifier
            hue = HueNotifier()

            if not hue.is_configured():
                logger.warning('Philips Hue bridge not configured - skipping light flash')
                logger.warning('Configure with Airflow Variables: hue_bridge_ip, hue_api_key, hue_light_ids (or hue_group_id)')
                return

            # Check if target lights or groups are configured
            if not hue.has_targets():
                logger.warning('Philips Hue targets not configured - both hue_light_ids and hue_group_id are empty')

                # Send Slack message about missing Hue configuration
                if SLACK_WEBHOOK_URL:
                    try:
                        slack = SlackNotifier(webhook_url=SLACK_WEBHOOK_URL)
                        message = (
                            '⚠️ *Hue Configuration Missing*\n\n'
                            'Weather alerts detected but Philips Hue is not properly configured.\n\n'
                            '*Missing Configuration:*\n'
                            '• hue_light_ids AND hue_group_id are both empty\n\n'
                            'Please configure one of the following Airflow Variables:\n'
                            '• `hue_group_id`: Group ID (e.g., "84" for Office)\n'
                            '• `hue_light_ids`: Comma-separated light IDs (e.g., "9,18")\n'
                        )
                        slack.send_message(message)
                        logger.info('✓ Sent Slack message about missing Hue configuration')
                    except Exception as e:
                        logger.error(f'Failed to send Slack config message: {e}')
                return

            # Flash lights for the determined alerts
            result = hue.flash_lights_for_weather(hue_alerts)
            success = result['success']
            responses = result['responses']

            # Log responses from Hue bridge with color information
            if responses:
                logger.info('Hue Light Flash Results:')
                for response in responses:
                    logger.info(f'  {response}')
            else:
                logger.info('No light flash responses')

            if success:
                logger.info('✓ Successfully flashed Philips Hue lights for weather alerts')
            else:
                logger.warning('✗ Failed to flash Philips Hue lights or no lights were configured')

        except Exception as e:
            logger.error(f'Error flashing Hue lights: {e}')
    else:
        logger.info('No weather alerts to trigger Hue lights')


def create_weather_visualizations(**context):
    """
    Generate visualizations of the past 14 days of weather data.

    Creates charts using matplotlib, plotly, and seaborn:
    - matplotlib: Static PNG charts (temperature timeline, daily ranges, etc.)
    - plotly: Interactive HTML charts (dashboard, heatmaps, 3D plots)
    - seaborn: Statistical visualizations (correlation, distributions)

    Charts are saved to /tmp and file paths are logged for reference.
    """
    # Get 14-day weather data from XCom
    weather_data_list = context['task_instance'].xcom_pull(
        task_ids='query_14day_weather',
        key='weather_data_14day'
    )

    if not weather_data_list:
        logger.warning('No weather data available for chart generation')
        return

    logger.info(f'Generating charts from {len(weather_data_list)} weather observations')

    try:
        # Generate all charts
        output_dir = '/tmp/weather_charts'
        import os
        os.makedirs(output_dir, exist_ok=True)

        all_charts = generate_all_weather_charts(
            weather_data_list=weather_data_list,
            output_dir=output_dir,
            libraries=['matplotlib', 'plotly', 'seaborn']
        )

        if not all_charts:
            logger.warning('No charts were generated')
            return

        # Log chart file paths
        logger.info('=' * 60)
        logger.info('GENERATED WEATHER CHARTS')
        logger.info('=' * 60)

        for library, charts in all_charts.items():
            logger.info(f'\n{library.upper()} Charts:')
            for chart_name, filepath in charts.items():
                logger.info(f'  • {chart_name}: {filepath}')

        logger.info('=' * 60)

        # Store chart paths in XCom for potential downstream tasks
        context['task_instance'].xcom_push(key='chart_files', value=all_charts)

        total_charts = sum(len(charts) for charts in all_charts.values())
        logger.info(f'✓ Successfully generated {total_charts} weather visualization charts')

    except Exception as e:
        logger.error(f'Error generating weather visualizations: {e}')
        import traceback
        logger.error(traceback.format_exc())


# ============================================================================
# Task Definitions
# ============================================================================

query_14day_task = PythonOperator(
    task_id='query_14day_weather',
    python_callable=query_14day_weather,
    dag=dag,
)

analyze_alerts_task = PythonOperator(
    task_id='analyze_weather_alerts',
    python_callable=analyze_weather_alerts,
    dag=dag,
)

send_alerts_task = PythonOperator(
    task_id='send_unified_alerts',
    python_callable=send_unified_alerts,
    dag=dag,
)

determine_extreme_alerts_task = PythonOperator(
    task_id='determine_extreme_alerts',
    python_callable=determine_extreme_alerts_from_api,
    dag=dag,
)

send_slack_alert_task = PythonOperator(
    task_id='send_slack_weather_alert',
    python_callable=send_slack_weather_alert,
    dag=dag,
)

send_report_task = PythonOperator(
    task_id='send_weather_report',
    python_callable=send_weather_report,
    dag=dag,
)

create_charts_task = PythonOperator(
    task_id='create_weather_visualizations',
    python_callable=create_weather_visualizations,
    dag=dag,
)

# ============================================================================
# Task Dependencies
# ============================================================================

# Main alert flow: query → analyze → send unified alerts
query_14day_task >> analyze_alerts_task >> send_alerts_task

# Chart generation runs in parallel with alert analysis (both depend on query)
query_14day_task >> create_charts_task

# Additional alert and report tasks that can run in parallel
determine_extreme_alerts_task >> send_slack_alert_task
send_report_task
