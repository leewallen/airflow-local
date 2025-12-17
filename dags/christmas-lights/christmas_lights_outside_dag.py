"""
Airflow DAG for controlling OUTSIDE Christmas lights.

This DAG:
1. Turns on outside Christmas lights every evening
2. Turns off outside Christmas lights late at night
3. Uses Philips Hue API to control lights

Schedule (configurable via Airflow Variables):
- Turn ON: Default 4:00 PM Pacific (variable: christmas_lights_outside_on_schedule)
- Turn OFF: Default 11:00 PM Pacific (variable: christmas_lights_outside_off_schedule)

Hue Configuration (configurable via Airflow Variables):
- Bridge IP: hue_bridge_ip (default: from environment)
- API Key: hue_api_key (default: from environment)
- Bridge Port: hue_bridge_port (default: 8889)
- Group ID: christmas_lights_outside_group_id (required)
"""

from airflow import DAG
from airflow.operators.python import PythonOperator
from airflow.models import Variable
from datetime import datetime, timedelta
import logging
import pytz
import os
import sys

# Add common directory to path for imports
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'common'))
from hue_notifications import HueNotifier

logger = logging.getLogger(__name__)

# ============================================================================
# Configuration
# ============================================================================

def get_outside_lights_config():
    """Get outside Christmas lights configuration from Airflow Variables or environment."""
    group_id = Variable.get('christmas_lights_outside_group_id', default_var=os.getenv('CHRISTMAS_LIGHTS_OUTSIDE_GROUP_ID', ''))
    return group_id

# Outside Christmas lights configuration
OUTSIDE_LIGHTS_GROUP_ID = get_outside_lights_config()

# Default DAG arguments
pacific = pytz.timezone('America/Los_Angeles')
default_args = {
    'owner': 'airflow',
    'depends_on_past': False,
    'start_date': pacific.localize(datetime(2024, 12, 1)),  # Start in December
    'retries': 2,
    'retry_delay': timedelta(minutes=2),
}

# ============================================================================
# Helper Functions
# ============================================================================

def turn_on_outside_lights(**context):
    """
    Turn on outside Christmas lights.

    Uses Hue API to turn on the lights with warm white color.
    """
    logger.info('=== Turning ON Outside Christmas Lights ===')

    if not OUTSIDE_LIGHTS_GROUP_ID:
        logger.error('Outside lights group ID not configured')
        raise ValueError('christmas_lights_outside_group_id variable must be set.')

    # Initialize Hue notifier
    notifier = HueNotifier()

    if not notifier.is_configured():
        logger.error('Hue bridge not configured')
        raise ValueError('Hue bridge not configured. Set hue_bridge_ip and hue_api_key variables.')

    # Use group ID for better control
    group_light_id = f'group_{OUTSIDE_LIGHTS_GROUP_ID}'

    # Turn on with warm white color
    # Hue color temperature: 366 mired = ~2732K (warm white)
    state = {
        'on': True,
        'bri': 254,      # Maximum brightness
        'ct': 366,       # Warm white color temperature
    }

    logger.info(f'Turning on {group_light_id} (Outside Christmas Lights)')
    logger.info(f'State: {state}')

    success = notifier.set_light_state(group_light_id, state)

    if success:
        logger.info('Outside Christmas lights turned ON successfully')
        return {'status': 'success', 'action': 'turned_on', 'group_id': OUTSIDE_LIGHTS_GROUP_ID}
    else:
        logger.error('Failed to turn on outside Christmas lights')
        raise Exception('Failed to turn on outside Christmas lights')


def turn_off_outside_lights(**context):
    """
    Turn off outside Christmas lights.

    Uses Hue API to turn off the lights.
    """
    logger.info('=== Turning OFF Outside Christmas Lights ===')

    if not OUTSIDE_LIGHTS_GROUP_ID:
        logger.error('Outside lights group ID not configured')
        raise ValueError('christmas_lights_outside_group_id variable must be set.')

    # Initialize Hue notifier
    notifier = HueNotifier()

    if not notifier.is_configured():
        logger.error('Hue bridge not configured')
        raise ValueError('Hue bridge not configured. Set hue_bridge_ip and hue_api_key variables.')

    # Use group ID
    group_light_id = f'group_{OUTSIDE_LIGHTS_GROUP_ID}'

    # Turn off
    state = {
        'on': False,
    }

    logger.info(f'Turning off {group_light_id} (Outside Christmas Lights)')
    logger.info(f'State: {state}')

    success = notifier.set_light_state(group_light_id, state)

    if success:
        logger.info('Outside Christmas lights turned OFF successfully')
        return {'status': 'success', 'action': 'turned_off', 'group_id': OUTSIDE_LIGHTS_GROUP_ID}
    else:
        logger.error('Failed to turn off outside Christmas lights')
        raise Exception('Failed to turn off outside Christmas lights')


# ============================================================================
# DAG Definition - Turn ON at 4 PM
# ============================================================================

dag_turn_on = DAG(
    'christmas_lights_outside_turn_on',
    default_args=default_args,
    description='Turn on outside Christmas lights at 4 PM Pacific',
    schedule_interval=Variable.get('christmas_lights_outside_on_schedule', default_var='0 16 * * *'),
    catchup=False,
    tags=['christmas', 'hue', 'lights', 'outside'],
)

turn_on_task = PythonOperator(
    task_id='turn_on_outside_christmas_lights',
    python_callable=turn_on_outside_lights,
    dag=dag_turn_on,
)

# ============================================================================
# DAG Definition - Turn OFF at 11 PM
# ============================================================================

dag_turn_off = DAG(
    'christmas_lights_outside_turn_off',
    default_args=default_args,
    description='Turn off outside Christmas lights at 11 PM Pacific',
    schedule_interval=Variable.get('christmas_lights_outside_off_schedule', default_var='0 23 * * *'),
    catchup=False,
    tags=['christmas', 'hue', 'lights', 'outside'],
)

turn_off_task = PythonOperator(
    task_id='turn_off_outside_christmas_lights',
    python_callable=turn_off_outside_lights,
    dag=dag_turn_off,
)
