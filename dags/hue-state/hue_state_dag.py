"""
Airflow DAG for fetching Philips Hue light state data.

This DAG:
1. Fetches current state of all lights from Philips Hue Bridge API
2. Transforms the API response to match the hue_state_observations table schema
3. Inserts the data into DuckDB
4. Cleans up old data (>30 days) to prevent unbounded growth

Schedule: Configurable via Airflow Variable 'hue_state_schedule' (default: every 15 minutes)

Note: Uses same Hue Bridge configuration as weather alerts DAG (hue_bridge_ip, hue_api_key, hue_bridge_port)
"""

from airflow import DAG
from airflow.operators.python import PythonOperator
from airflow.models import Variable
from datetime import datetime, timedelta, timezone
import json
import logging
import pytz
import requests
import os

logger = logging.getLogger(__name__)

# ============================================================================
# Configuration
# ============================================================================

# Get Hue Bridge configuration from Airflow Variables (same as weather alerts DAG)
# Falls back to environment variables if not set in Airflow
def get_hue_config():
    """Get Hue Bridge configuration from Airflow Variables or environment."""
    bridge_ip = Variable.get('hue_bridge_ip', default_var=os.getenv('HUE_BRIDGE_IP', ''))
    api_key = Variable.get('hue_api_key', default_var=os.getenv('HUE_API_KEY', ''))
    bridge_port = Variable.get('hue_bridge_port', default_var=os.getenv('HUE_BRIDGE_PORT', '8889'))

    return bridge_ip, api_key, bridge_port

HUE_BRIDGE_IP, HUE_API_KEY, HUE_BRIDGE_PORT = get_hue_config()

if not HUE_BRIDGE_IP or not HUE_API_KEY:
    logger.warning('Hue Bridge not configured. Set hue_bridge_ip and hue_api_key Airflow Variables.')

# Build Hue API base URL
# Note: hue_bridge_ip should be set to the Docker host IP (e.g., 'host.docker.internal' or '172.17.0.1')
# when running inside Docker container to access the proxy running on the host
HUE_API_BASE_URL = f'http://{HUE_BRIDGE_IP}:{HUE_BRIDGE_PORT}/api/{HUE_API_KEY}'

# Default DAG arguments
pacific = pytz.timezone('America/Los_Angeles')
default_args = {
    'owner': 'airflow',
    'depends_on_past': False,
    'start_date': pacific.localize(datetime(2024, 12, 1)),
    'retries': 3,
    'retry_delay': timedelta(minutes=2),
}

# ============================================================================
# DAG Definition
# ============================================================================

dag = DAG(
    'fetch_hue_state_data',
    default_args=default_args,
    description='Fetch Philips Hue light state data and store in DuckDB',
    schedule_interval=Variable.get('hue_state_schedule', default_var='*/15 * * * *'),
    catchup=False,
    tags=['hue', 'philips-hue', 'smart-home', 'hue-state'],
)

# ============================================================================
# Task 1: Fetch All Light States from Hue Bridge
# ============================================================================


def fetch_hue_lights(**context):
    """
    Fetch all light states from Philips Hue Bridge API.

    Returns:
        dict: Light states keyed by light ID
    """
    if not HUE_BRIDGE_IP or not HUE_API_KEY:
        raise ValueError('Hue Bridge not configured. Set HUE_BRIDGE_IP and HUE_API_KEY.')

    logger.info(f'Fetching light states from Hue Bridge at {HUE_API_BASE_URL}')

    try:
        # Fetch all lights
        response = requests.get(
            f'{HUE_API_BASE_URL}/lights',
            timeout=10
        )
        response.raise_for_status()
        lights_data = response.json()

        logger.info(f'Successfully fetched {len(lights_data)} lights from Hue Bridge')
        logger.info('=' * 80)
        logger.info('HUE BRIDGE API RESPONSE')
        logger.info('=' * 80)
        logger.info(json.dumps(lights_data, indent=2))
        logger.info('=' * 80)

        # Push to XCom for next task
        context['ti'].xcom_push(key='lights_data', value=lights_data)

        return lights_data

    except requests.exceptions.RequestException as e:
        logger.error(f'Failed to fetch Hue lights: {str(e)}')
        raise


fetch_lights = PythonOperator(
    task_id='fetch_hue_lights',
    python_callable=fetch_hue_lights,
    dag=dag,
)

# ============================================================================
# Task 2: Transform Light States to Database Schema
# ============================================================================


def transform_hue_states(**context):
    """
    Transform Hue API response to match hue_state_observations table schema.

    Converts Hue API light objects to flat SQL insert records.
    """
    # Get lights data from previous task
    lights_data = context['ti'].xcom_pull(
        task_ids='fetch_hue_lights',
        key='lights_data'
    )

    if not lights_data:
        raise ValueError('No lights data received from API')

    observation_time = datetime.now(timezone.utc).isoformat()

    transformed_records = []

    for light_id, light_info in lights_data.items():
        state = light_info.get('state', {})
        capabilities = light_info.get('capabilities', {})
        control = capabilities.get('control', {})

        # Get color temperature range if supported
        ct_range = control.get('ct', {})
        min_ct = ct_range.get('min') if isinstance(ct_range, dict) else None
        max_ct = ct_range.get('max') if isinstance(ct_range, dict) else None

        # Get XY color coordinates if available
        xy = state.get('xy', [None, None])
        xy_x = xy[0] if len(xy) > 0 else None
        xy_y = xy[1] if len(xy) > 1 else None

        record = {
            'observation_time': observation_time,
            'light_id': light_id,
            'light_name': light_info.get('name'),
            'light_type': light_info.get('type'),
            'model_id': light_info.get('modelid'),
            'manufacturer_name': light_info.get('manufacturername'),
            'product_name': light_info.get('productname'),

            # State
            'on': state.get('on'),
            'brightness': state.get('bri'),
            'hue': state.get('hue'),
            'saturation': state.get('sat'),
            'color_temp': state.get('ct'),
            'color_mode': state.get('colormode'),

            # CIE color space
            'xy_x': xy_x,
            'xy_y': xy_y,

            # State metadata
            'alert': state.get('alert'),
            'effect': state.get('effect'),
            'transition_time': state.get('transitiontime'),
            'reachable': state.get('reachable'),

            # Capabilities
            'supports_color': 'xy' in control or 'hue' in control,
            'supports_color_temp': 'ct' in control,
            'min_color_temp': min_ct,
            'max_color_temp': max_ct,

            # Group/scene context (not available from lights endpoint, set to None)
            'group_id': None,
            'group_name': None,
            'active_scene_id': None,
            'active_scene_name': None,
        }

        transformed_records.append(record)

        logger.info(f'Transformed light {light_id} ({light_info.get("name")}): '
                   f'on={state.get("on")}, bri={state.get("bri")}, reachable={state.get("reachable")}')

    logger.info(f'Transformed {len(transformed_records)} light state records')

    # Push to XCom for next task
    context['ti'].xcom_push(key='transformed_records', value=transformed_records)

    return transformed_records


transform_states = PythonOperator(
    task_id='transform_hue_states',
    python_callable=transform_hue_states,
    dag=dag,
)

# ============================================================================
# Task 3: Insert Light States into DuckDB
# ============================================================================


def insert_hue_states(**context):
    """Execute SQL to insert light state records into DuckDB."""
    from airflow.providers.postgres.hooks.postgres import PostgresHook

    # Get transformed records from previous task
    records = context['ti'].xcom_pull(
        task_ids='transform_hue_states',
        key='transformed_records'
    )

    if not records:
        raise ValueError('No transformed records available')

    logger.info(f'Inserting {len(records)} light state records into DuckDB')

    # Column order matching table schema
    # Note: 'on' is quoted because it's a reserved keyword in SQL
    columns = [
        'observation_time', 'light_id', 'light_name', 'light_type', 'model_id',
        'manufacturer_name', 'product_name', '"on"', 'brightness', 'hue',
        'saturation', 'color_temp', 'color_mode', 'xy_x', 'xy_y', 'alert',
        'effect', 'transition_time', 'reachable', 'supports_color',
        'supports_color_temp', 'min_color_temp', 'max_color_temp',
        'group_id', 'group_name', 'active_scene_id', 'active_scene_name'
    ]

    # Unquoted column names for accessing record dict keys
    record_keys = [
        'observation_time', 'light_id', 'light_name', 'light_type', 'model_id',
        'manufacturer_name', 'product_name', 'on', 'brightness', 'hue',
        'saturation', 'color_temp', 'color_mode', 'xy_x', 'xy_y', 'alert',
        'effect', 'transition_time', 'reachable', 'supports_color',
        'supports_color_temp', 'min_color_temp', 'max_color_temp',
        'group_id', 'group_name', 'active_scene_id', 'active_scene_name'
    ]

    # Build batch insert statement
    values_list = []
    for record in records:
        values = []
        for col in record_keys:
            val = record.get(col)
            if val is None:
                values.append('NULL')
            elif isinstance(val, bool):
                values.append('true' if val else 'false')
            elif isinstance(val, str):
                # Escape single quotes
                escaped = val.replace("'", "''")
                values.append(f"'{escaped}'")
            elif isinstance(val, (int, float)):
                values.append(str(val))
            else:
                values.append(f"'{val}'")
        values_list.append(f"({', '.join(values)})")

    sql = f"""
    INSERT INTO hue_state_observations (
        {', '.join(columns)}
    ) VALUES
        {', '.join(values_list)}
    """

    # Execute SQL
    hook = PostgresHook(postgres_conn_id='duckdb_default')
    hook.run(sql, autocommit=True)

    logger.info(f'Successfully inserted {len(records)} light state records into DuckDB')


insert_states = PythonOperator(
    task_id='insert_hue_states',
    python_callable=insert_hue_states,
    dag=dag,
)

# ============================================================================
# Task 4: Cleanup Old Data (>30 days)
# ============================================================================


def cleanup_old_hue_data(**context):
    """Delete hue_state_observations records older than 30 days."""
    from airflow.providers.postgres.hooks.postgres import PostgresHook

    logger.info('Cleaning up Hue state data older than 30 days')

    sql = """
    DELETE FROM hue_state_observations
    WHERE observation_time < CURRENT_TIMESTAMP - INTERVAL '30 days'
    """

    hook = PostgresHook(postgres_conn_id='duckdb_default')
    hook.run(sql, autocommit=True)

    logger.info('Successfully cleaned up old Hue state data')


cleanup_old_data = PythonOperator(
    task_id='cleanup_old_hue_data',
    python_callable=cleanup_old_hue_data,
    dag=dag,
)

# ============================================================================
# Task Dependencies
# ============================================================================

fetch_lights >> transform_states >> insert_states >> cleanup_old_data
