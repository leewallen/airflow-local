"""
Philips Hue notifications integration for Airflow.

This module provides Philips Hue light control capabilities for alerting
based on weather conditions via the Hue API.
"""

import os
import json
import logging
import time
from typing import Dict, List, Optional
import requests
from airflow.models import Variable

logger = logging.getLogger(__name__)


class HueNotifier:
    """Manages Philips Hue light flashing for weather alerts."""

    # Hue color values (0-65535, where 0=Red, 21845=Green, 43690=Blue, 65535=Red)
    # Calculated from degrees: (degrees / 360) * 65535
    HUE_COLORS = {
        'rain': 43690,           # Blue (240°)
        'heat': 0,               # Red (0°)
        'air_quality': 10922,    # Yellow (60°)
        'snow': 54613,           # Purple/Magenta (300°)
    }

    # Alert type configurations
    ALERT_TYPES = {
        'rain': {'hue': 43690, 'alert': 'lselect', 'color_name': 'Blue'},
        'heat': {'hue': 0, 'alert': 'lselect', 'color_name': 'Red'},
        'air_quality': {'hue': 10922, 'alert': 'lselect', 'color_name': 'Yellow'},
        'snow': {'hue': 54613, 'alert': 'lselect', 'color_name': 'Purple'},
    }

    def __init__(self, bridge_ip: str = None, api_key: str = None, bridge_port: int = None):
        """
        Initialize Hue notifier with bridge IP and API key.

        Args:
            bridge_ip: Philips Hue bridge IP address. If not provided, will try to get
                      from Airflow Variable 'hue_bridge_ip' or HUE_BRIDGE_IP env var.
            api_key: Philips Hue API key/username. If not provided, will try to get
                    from Airflow Variable 'hue_api_key' or HUE_API_KEY env var.
            bridge_port: Port for Hue bridge (default 80). Can override via HUE_BRIDGE_PORT env var.
        """
        self.bridge_ip = bridge_ip or Variable.get('hue_bridge_ip', default_var=os.getenv('HUE_BRIDGE_IP', ''))
        self.api_key = api_key or Variable.get('hue_api_key', default_var=os.getenv('HUE_API_KEY', ''))
        self.bridge_port = bridge_port or int(Variable.get('hue_bridge_port', default_var=os.getenv('HUE_BRIDGE_PORT', '80')))
        self.light_ids = Variable.get('hue_light_ids', default_var=os.getenv('HUE_LIGHT_IDS', ''))
        self.group_id = Variable.get('hue_group_id', default_var=os.getenv('HUE_GROUP_ID', ''))

        if self.bridge_ip and self.api_key:
            logger.info('Hue notifier initialized')
            logger.info(f'  Bridge: {self.bridge_ip}:{self.bridge_port}')
            logger.info(f'  Base URL: {self._get_base_url()}')
            if self.light_ids:
                logger.info(f'  Target Lights: {self.light_ids}')
            elif self.group_id:
                logger.info(f'  Target Group: {self.group_id}')
        else:
            logger.warning('Hue bridge IP or API key not configured')

    def is_configured(self) -> bool:
        """Check if Hue bridge is properly configured."""
        return bool(self.bridge_ip and self.api_key)

    def has_targets(self) -> bool:
        """Check if target lights or groups are configured."""
        return bool(self.group_id or self.light_ids)

    def _get_base_url(self) -> str:
        """Get the base URL for Hue API calls."""
        return f'http://{self.bridge_ip}:{self.bridge_port}/api/{self.api_key}'

    def _get_target_lights(self) -> List[str]:
        """
        Get list of target light IDs.

        Returns group ID if hue_group_id is configured (preferred),
        otherwise returns individual light IDs if hue_light_ids is configured.

        Returns:
            List with group ID, list of light IDs, or empty list if not configured
        """
        if self.group_id:
            # Prefer group ID if configured
            return [f'group_{self.group_id}']
        elif self.light_ids:
            # Fall back to individual light IDs
            return [lid.strip() for lid in self.light_ids.split(',') if lid.strip()]
        return []

    def get_light_state(self, light_id: str) -> Optional[Dict]:
        """
        Get current state of a light.

        Args:
            light_id: ID of the light (or group_ID for groups)

        Returns:
            Dictionary with light state or None if failed
        """
        if not self.is_configured():
            logger.warning('Hue bridge not configured, cannot get light state')
            return None

        try:
            is_group = light_id.startswith('group_')
            actual_id = light_id.replace('group_', '')
            endpoint = 'groups' if is_group else 'lights'

            url = f'{self._get_base_url()}/{endpoint}/{actual_id}'
            logger.debug(f'Getting state for {endpoint} {actual_id}')
            logger.debug(f'  URL: {url}')

            response = requests.get(url, timeout=5)

            if response.status_code == 200:
                return response.json()
            else:
                logger.warning(f'Failed to get {endpoint} {actual_id} state: {response.status_code}')
                logger.warning(f'  URL: {url}')
                return None
        except requests.exceptions.RequestException as e:
            logger.error(f'Error getting light state: {e}')
            return None

    def set_light_state(self, light_id: str, state: Dict) -> bool:
        """
        Set the state of a light or group.

        Args:
            light_id: ID of the light (or group_ID for groups)
            state: Dictionary with state properties (hue, sat, bri, on, etc.)

        Returns:
            True if successful, False otherwise
        """
        if not self.is_configured():
            logger.warning('Hue bridge not configured, cannot set light state')
            return False

        try:
            is_group = light_id.startswith('group_')
            actual_id = light_id.replace('group_', '')
            endpoint = 'groups' if is_group else 'lights'
            # Groups use /action endpoint, lights use /state endpoint
            state_endpoint = 'action' if is_group else 'state'

            url = f'{self._get_base_url()}/{endpoint}/{actual_id}/{state_endpoint}'
            logger.debug(f'Setting state for {endpoint} {actual_id}')
            logger.debug(f'  URL: {url}')
            logger.debug(f'  Payload: {state}')

            response = requests.put(url, json=state, timeout=5)

            if response.status_code == 200:
                logger.debug(f'Successfully set state for {endpoint} {actual_id}')
                return True
            else:
                logger.warning(f'Failed to set {endpoint} {actual_id} state: {response.status_code}')
                logger.warning(f'  Response: {response.text}')
                return False
        except requests.exceptions.RequestException as e:
            logger.error(f'Error setting light state: {e}')
            return False

    def flash_light(self, light_id: str, hue_value: int = None, alert_type: str = 'lselect', duration: float = None) -> tuple:
        """
        Flash a light with the specified color and alert type.

        Process:
        1. Capture the current light state
        2. Set the light to the alert color with max brightness/saturation
        3. Send the alert signal to flash the light
        4. Wait for the alert to complete
        5. Restore the light to its original state

        Args:
            light_id: ID of the light to flash (or group_ID for groups)
            hue_value: Hue color value (0-65535). If provided, sets color before flashing.
            alert_type: Alert type ('lselect' for 7.5-second flash, 'select' for 0.5-second flash)
            duration: Custom duration in seconds (overrides alert_type default). If None, uses alert_type default.

        Returns:
            Tuple of (success: bool, response_text: str)
        """
        if not self.is_configured():
            logger.warning('Hue bridge not configured, cannot flash light')
            return (False, 'Hue bridge not configured')

        is_group = light_id.startswith('group_')
        actual_id = light_id.replace('group_', '')
        endpoint = 'groups' if is_group else 'lights'

        # Step 1: Capture current state
        logger.info(f'Capturing current state for {endpoint} {actual_id}')
        original_state = self.get_light_state(light_id)

        if original_state is None:
            logger.warning(f'Could not capture state for {endpoint} {actual_id}, skipping alert')
            return (False, 'Failed to capture original state')

        # Extract the relevant state information based on endpoint type
        if is_group:
            # For groups, we need to restore the 'action' properties (hue, sat, bri, on, etc.)
            state_to_restore = original_state.get('action', {})
        else:
            # For lights, the state is in the 'state' object
            state_to_restore = original_state.get('state', {})

        logger.debug(f'Original state: {json.dumps(state_to_restore)}')

        try:
            # Groups use /action endpoint, lights use /state endpoint
            state_endpoint = 'action' if is_group else 'state'
            url = f'{self._get_base_url()}/{endpoint}/{actual_id}/{state_endpoint}'

            # Step 2: Set light to alert color (before sending alert signal)
            if hue_value is not None:
                color_payload = {
                    'hue': hue_value,
                    'sat': 254,      # Maximum saturation for vibrant color
                    'bri': 254,      # Maximum brightness
                }
                logger.info(f'Setting {endpoint} {actual_id} to alert color')
                logger.info(f'  Payload: {color_payload}')

                color_response = requests.put(url, json=color_payload, timeout=5)
                if color_response.status_code != 200:
                    logger.warning(f'Failed to set color for {endpoint} {actual_id}')

                # Wait a moment for color to be applied
                time.sleep(0.5)

            # Step 3: Send alert signal to flash the light
            alert_payload = {'alert': alert_type}
            logger.info(f'Sending alert signal to {endpoint} {actual_id}')
            logger.info(f'  URL: {url}')
            logger.info(f'  Payload: {alert_payload}')

            response = requests.put(url, json=alert_payload, timeout=5)

            if response.status_code == 200:
                # Hue API returns 200 even for errors, so check response JSON
                try:
                    response_data = response.json()
                    # Response is typically a list of objects
                    if isinstance(response_data, list) and len(response_data) > 0:
                        first_item = response_data[0]
                        # Check if there's an error in the response
                        if 'error' in first_item:
                            error_info = first_item['error']
                            error_msg = f"Hue API Error {error_info.get('type', 'unknown')}: {error_info.get('description', 'unknown error')}"
                            logger.warning(f'Failed to flash {endpoint} {actual_id}: {error_msg}')
                            logger.warning(f'  Response: {json.dumps(response_data)}')
                            return (False, json.dumps(response_data))
                        elif 'success' in first_item:
                            logger.info(f'Successfully flashed {endpoint} {actual_id}')
                            flash_response = json.dumps(response_data)
                        else:
                            logger.info(f'Successfully flashed {endpoint} {actual_id}')
                            flash_response = json.dumps(response_data)
                    else:
                        # If no error or success key, treat as success
                        logger.info(f'Successfully flashed {endpoint} {actual_id}')
                        flash_response = json.dumps(response_data)
                except (json.JSONDecodeError, KeyError, IndexError) as e:
                    # If we can't parse response, log but treat HTTP 200 as success
                    logger.info(f'Successfully flashed {endpoint} {actual_id}')
                    flash_response = response.text

                # Step 4: Wait for alert to complete
                # Use custom duration if provided, otherwise use alert_type default
                # 'lselect' = 7.5 second flash, 'select' = 0.5 second flash
                if duration is not None:
                    alert_duration = duration
                else:
                    alert_duration = 7.5 if alert_type == 'lselect' else 0.5
                logger.info(f'Waiting {alert_duration} seconds for alert to complete...')
                time.sleep(alert_duration)

                # Step 5: Restore original state
                logger.info(f'Restoring original state for {endpoint} {actual_id}')
                restore_success = self.set_light_state(light_id, state_to_restore)

                if restore_success:
                    logger.info(f'Successfully restored original state for {endpoint} {actual_id}')
                else:
                    logger.warning(f'Failed to restore original state for {endpoint} {actual_id}')

                return (True, flash_response)
            else:
                logger.warning(f'Failed to flash {endpoint} {actual_id}: {response.status_code}')
                logger.warning(f'  URL: {url}')
                logger.warning(f'  Response: {response.text}')
                return (False, response.text)
        except requests.exceptions.RequestException as e:
            logger.error(f'Error flashing light: {e}')
            return (False, str(e))

    def flash_lights_for_weather(self, alert_conditions: List[str]) -> Dict:
        """
        Flash lights for given weather conditions with color coding.

        Flashes lights in priority order: rain (blue), snow (purple), heat (red), air_quality (yellow).
        Each alert type is displayed with its corresponding color.
        If no target lights are configured, logs warning and returns False.

        Args:
            alert_conditions: List of alert types (e.g., ['rain', 'heat', 'snow', 'air_quality'])

        Returns:
            Dictionary with success status and responses: {'success': bool, 'responses': list}
        """
        if not self.is_configured():
            logger.warning('Hue bridge not configured, skipping light flash')
            return {'success': False, 'responses': ['Hue bridge not configured']}

        if not alert_conditions:
            logger.info('No weather alerts to flash')
            return {'success': False, 'responses': ['No weather alerts']}

        target_lights = self._get_target_lights()
        if not target_lights:
            logger.warning('No target lights configured (hue_light_ids or hue_group_id)')
            return {'success': False, 'responses': ['No target lights configured']}

        # Flash lights in priority order with color mapping
        flashed_count = 0
        responses = []
        alert_order = ['rain', 'snow', 'heat', 'air_quality']

        for alert_type in alert_order:
            if alert_type not in alert_conditions:
                continue

            # Get alert configuration
            if alert_type not in self.ALERT_TYPES:
                logger.warning(f'Unknown alert type: {alert_type}')
                continue

            alert_config = self.ALERT_TYPES[alert_type]
            color_name = alert_config['color_name']
            hue_value = alert_config['hue']

            logger.info(f'Flashing lights for {alert_type.upper()} alert ({color_name})')

            for light_id in target_lights:
                success, response_text = self.flash_light(light_id, hue_value=hue_value, duration=5.0)
                if success:
                    flashed_count += 1
                    logger.info(f'Flashed {light_id} for {alert_type} alert ({color_name})')
                    responses.append(f'{light_id} ({alert_type}/{color_name}): {response_text}')
                else:
                    responses.append(f'{light_id} ({alert_type}/{color_name}) - FAILED: {response_text}')

            # 2-second delay between different alert types if multiple alerts
            if alert_type != alert_order[-1] and len(alert_conditions) > 1:
                import time
                time.sleep(2)

        success = flashed_count > 0
        logger.info(f'Weather alert flash complete: {flashed_count} light(s) flashed')
        return {'success': success, 'responses': responses}
