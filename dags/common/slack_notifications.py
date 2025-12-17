"""
Slack notifications integration for Airflow.

This module provides Slack message sending capabilities via incoming webhooks
for alerts, reports, and task notifications.
"""

import os
import json
import logging
from typing import Dict, List, Optional
import requests

logger = logging.getLogger(__name__)


class SlackNotifier:
    """Manages Slack notifications via incoming webhooks and file uploads."""

    def __init__(self, webhook_url: str = None, bot_token: str = None):
        """
        Initialize Slack notifier with webhook URL and optional bot token.

        Args:
            webhook_url: Slack incoming webhook URL. If not provided, will try to get
                        from SLACK_WEBHOOK_URL environment variable or Airflow Variable.
            bot_token: Slack bot token for file uploads. If not provided, will try to get
                      from SLACK_BOT_TOKEN environment variable or Airflow Variable.
        """
        # Try environment variables first, then fall back to Airflow Variables
        self.webhook_url = webhook_url or os.getenv('SLACK_WEBHOOK_URL')
        self.bot_token = bot_token or os.getenv('SLACK_BOT_TOKEN')

        # If not in environment, try Airflow Variables
        if not self.webhook_url:
            try:
                from airflow.models import Variable
                self.webhook_url = Variable.get('slack_webhook_url', default_var=None)
            except Exception:
                pass  # Airflow not available or variable not set

        if not self.bot_token:
            try:
                from airflow.models import Variable
                self.bot_token = Variable.get('slack_bot_token', default_var=None)
            except Exception:
                pass  # Airflow not available or variable not set

        if not self.webhook_url:
            logger.warning('No Slack webhook URL configured')
        if not self.bot_token:
            logger.warning('No Slack bot token configured (required for file uploads)')

    def is_configured(self) -> bool:
        """Check if Slack webhook is configured."""
        return bool(self.webhook_url)

    def is_file_upload_configured(self) -> bool:
        """Check if Slack bot token is configured for file uploads."""
        return bool(self.bot_token)

    def upload_file(
        self,
        file_path: str,
        channels: Optional[str] = None,
        title: Optional[str] = None,
        initial_comment: Optional[str] = None,
        thread_ts: Optional[str] = None
    ) -> bool:
        """
        Upload a file to Slack using the Slack Web API.

        Args:
            file_path: Path to the file to upload
            channels: Comma-separated list of channel IDs (e.g., "C1234567890,C2345678901")
            title: Title of the file
            initial_comment: Initial comment to add to the file
            thread_ts: Thread timestamp to upload file to a thread

        Returns:
            bool: True if uploaded successfully, False otherwise
        """
        if not self.is_file_upload_configured():
            logger.error('Slack bot token not configured, cannot upload file')
            return False

        if not os.path.exists(file_path):
            logger.error(f'File not found: {file_path}')
            return False

        try:
            with open(file_path, 'rb') as file_content:
                # Prepare multipart form data
                files = {'file': file_content}
                data = {}

                if channels:
                    data['channels'] = channels
                if title:
                    data['title'] = title
                if initial_comment:
                    data['initial_comment'] = initial_comment
                if thread_ts:
                    data['thread_ts'] = thread_ts

                # Upload file using Slack Web API
                response = requests.post(
                    'https://slack.com/api/files.upload',
                    headers={'Authorization': f'Bearer {self.bot_token}'},
                    data=data,
                    files=files,
                    timeout=30
                )

                response.raise_for_status()
                result = response.json()

                if result.get('ok'):
                    logger.info(f'Successfully uploaded file to Slack: {file_path}')
                    return True
                else:
                    logger.error(f'Slack API error: {result.get("error", "Unknown error")}')
                    return False

        except requests.exceptions.RequestException as e:
            logger.error(f'Failed to upload file to Slack: {str(e)}')
            return False
        except Exception as e:
            logger.error(f'Unexpected error uploading file: {str(e)}')
            return False

    def upload_weather_charts(
        self,
        chart_files: List[str],
        channels: Optional[str] = None,
        location: str = "Weather Station"
    ) -> Dict[str, bool]:
        """
        Upload multiple weather chart files to Slack.

        Args:
            chart_files: List of file paths to upload
            channels: Comma-separated list of channel IDs
            location: Location name for the charts

        Returns:
            Dict mapping file paths to upload success status
        """
        if not self.is_file_upload_configured():
            logger.error('Slack bot token not configured, cannot upload charts')
            return {file: False for file in chart_files}

        results = {}

        for file_path in chart_files:
            # Extract chart name from filename
            filename = os.path.basename(file_path)
            chart_name = filename.replace('weather_', '').replace('.html', '').replace('.png', '').replace('_', ' ').title()

            title = f"{location} - {chart_name}"
            initial_comment = f"📊 Weather visualization: {chart_name}"

            success = self.upload_file(
                file_path=file_path,
                channels=channels,
                title=title,
                initial_comment=initial_comment
            )

            results[file_path] = success

        return results

    def send_message(self, text: str, blocks: List[Dict] = None) -> bool:
        """
        Send a simple text message to Slack.

        Args:
            text: Plain text message
            blocks: Optional Block Kit blocks for rich formatting

        Returns:
            bool: True if sent successfully, False otherwise
        """
        if not self.is_configured():
            logger.warning('Slack webhook not configured, skipping message')
            return False

        payload = {'text': text}
        if blocks:
            payload['blocks'] = blocks

        try:
            response = requests.post(
                self.webhook_url,
                json=payload,
                timeout=10
            )
            response.raise_for_status()
            logger.info(f'Slack message sent successfully')
            return True
        except requests.exceptions.RequestException as e:
            logger.error(f'Failed to send Slack message: {str(e)}')
            return False

    def send_weather_alert(
        self,
        location: str,
        alerts: List[str],
        temperature: float,
        temp_unit: str,
        wind_speed: float,
        wind_unit: str,
        condition: str,
        emoji: str = '⚠️'
    ) -> bool:
        """
        Send a formatted weather alert to Slack.

        Args:
            location: City/location name
            alerts: List of alert messages
            temperature: Current temperature value
            temp_unit: Temperature unit (°C or °F)
            wind_speed: Current wind speed
            wind_unit: Wind speed unit (mph or km/h)
            condition: Weather condition description
            emoji: Emoji to use in header

        Returns:
            bool: True if sent successfully, False otherwise
        """
        if not self.is_configured():
            logger.warning('Slack webhook not configured, skipping alert')
            return False

        # Build alert text
        alert_text = '\n'.join(f'• {alert}' for alert in alerts)

        blocks = [
            {
                'type': 'header',
                'text': {
                    'type': 'plain_text',
                    'text': f'{emoji} Weather Alert - {location}',
                    'emoji': True
                }
            },
            {
                'type': 'section',
                'text': {
                    'type': 'mrkdwn',
                    'text': f'*Extreme Weather Conditions Detected*\n\n{alert_text}'
                }
            },
            {
                'type': 'divider'
            },
            {
                'type': 'section',
                'fields': [
                    {
                        'type': 'mrkdwn',
                        'text': f'*Temperature*\n{temperature}{temp_unit}'
                    },
                    {
                        'type': 'mrkdwn',
                        'text': f'*Wind Speed*\n{wind_speed} {wind_unit}'
                    },
                    {
                        'type': 'mrkdwn',
                        'text': f'*Conditions*\n{condition}'
                    },
                    {
                        'type': 'mrkdwn',
                        'text': f'*Location*\n{location}'
                    }
                ]
            }
        ]

        return self.send_message(
            text=f'Weather Alert: {location}',
            blocks=blocks
        )

    def determine_weather_emoji(
        self,
        predominant_weather: Optional[str],
        avg_cloudiness: Optional[float],
        total_rain: float,
        avg_wind: float,
        wind_unit: str
    ) -> str:
        """
        Determine appropriate weather emoji based on conditions.

        Priority order:
        1. Severe weather (thunderstorm, snow)
        2. Precipitation (rain, drizzle)
        3. Atmospheric conditions (fog, mist)
        4. Wind conditions
        5. Sky conditions (clear, clouds)
        6. Default fallback

        Args:
            predominant_weather: Most common weather_main value from 48h period
            avg_cloudiness: Average cloud coverage percentage (0-100)
            total_rain: Total rainfall in mm
            avg_wind: Average wind speed
            wind_unit: Wind speed unit (mph or km/h)

        Returns:
            str: Weather emoji
        """
        # Normalize inputs
        weather = predominant_weather.lower() if predominant_weather else None
        cloudiness = float(avg_cloudiness) if avg_cloudiness is not None else 0

        # Convert wind speed to MPH for threshold comparison
        wind_mph = avg_wind
        if wind_unit.lower() in ['km/h', 'kph']:
            wind_mph = avg_wind * 0.621371  # Convert km/h to mph

        # Priority 1: Severe Weather / Precipitation
        if weather == 'thunderstorm':
            return '🌩️'

        if weather == 'snow':
            return '❄️'

        if weather in ('rain', 'drizzle') or total_rain > 0:
            return '☔'

        # Priority 2: Atmospheric Conditions
        if weather in ('mist', 'fog', 'smoke', 'haze', 'dust', 'sand', 'ash'):
            return '🌫️'

        # Priority 3: Wind Conditions (only if not overridden by precipitation)
        if wind_mph >= 10:
            return '💨'

        # Priority 4: Sky Conditions
        if weather == 'clear':
            if cloudiness < 20:
                return '☀️'
            else:
                return '🌤️'

        if weather == 'clouds':
            if cloudiness < 50:
                return '🌤️'
            else:
                return '☁️'

        # Fallback: Default emoji
        return '📊'

    def send_weather_report(
        self,
        location: str,
        avg_temp: float,
        min_temp: float,
        max_temp: float,
        current_temp: float,
        temp_unit: str,
        avg_wind: float,
        wind_unit: str,
        total_rain: float,
        observation_count: int,
        avg_temp_14d: Optional[float] = None,
        min_temp_14d: Optional[float] = None,
        max_temp_14d: Optional[float] = None,
        days_of_data: Optional[float] = None,
        predominant_weather: Optional[str] = None,
        avg_cloudiness: Optional[float] = None
    ) -> bool:
        """
        Send a formatted weather report to Slack.

        Args:
            location: City/location name
            avg_temp: Average temperature (48h)
            min_temp: Minimum temperature (48h)
            max_temp: Maximum temperature (48h)
            current_temp: Current temperature
            temp_unit: Temperature unit (°C or °F)
            avg_wind: Average wind speed
            wind_unit: Wind speed unit (mph or km/h)
            total_rain: Total rainfall
            observation_count: Number of observations in 48h period
            avg_temp_14d: Average temperature over 14 days (optional)
            min_temp_14d: Minimum temperature over 14 days (optional)
            max_temp_14d: Maximum temperature over 14 days (optional)
            days_of_data: Number of days with data (optional)
            predominant_weather: Most common weather_main value from 48h (optional)
            avg_cloudiness: Average cloud coverage percentage (optional)

        Returns:
            bool: True if sent successfully, False otherwise
        """
        if not self.is_configured():
            logger.warning('Slack webhook not configured, skipping report')
            return False

        # Determine dynamic weather emoji based on conditions
        weather_emoji = self.determine_weather_emoji(
            predominant_weather=predominant_weather,
            avg_cloudiness=avg_cloudiness,
            total_rain=total_rain,
            avg_wind=avg_wind,
            wind_unit=wind_unit
        )

        blocks = [
            {
                'type': 'header',
                'text': {
                    'type': 'plain_text',
                    'text': f'{weather_emoji} Weather Report - {location}',
                    'emoji': True
                }
            },
            {
                'type': 'section',
                'text': {
                    'type': 'mrkdwn',
                    'text': '*48-Hour Weather Summary*'
                }
            },
            {
                'type': 'section',
                'fields': [
                    {
                        'type': 'mrkdwn',
                        'text': f'*Current Temperature*\n{current_temp}{temp_unit}'
                    },
                    {
                        'type': 'mrkdwn',
                        'text': f'*Average Temperature*\n{avg_temp}{temp_unit}'
                    },
                    {
                        'type': 'mrkdwn',
                        'text': f'*Min Temperature*\n{min_temp}{temp_unit}'
                    },
                    {
                        'type': 'mrkdwn',
                        'text': f'*Max Temperature*\n{max_temp}{temp_unit}'
                    },
                    {
                        'type': 'mrkdwn',
                        'text': f'*Average Wind Speed*\n{avg_wind} {wind_unit}'
                    },
                    {
                        'type': 'mrkdwn',
                        'text': f'*Total Rainfall*\n{total_rain} in'
                    },
                    {
                        'type': 'mrkdwn',
                        'text': f'*Observations*\n{observation_count} data points'
                    }
                ]
            }
        ]

        # Add 14-day stats if available
        if avg_temp_14d is not None or min_temp_14d is not None or max_temp_14d is not None:
            if days_of_data and days_of_data < 14:
                period_text = f'*14-Day Weather Summary* (⚠️ Only {days_of_data} days of data available)'
            else:
                period_text = '*14-Day Weather Summary*'

            blocks.append({
                'type': 'divider'
            })
            blocks.append({
                'type': 'section',
                'text': {
                    'type': 'mrkdwn',
                    'text': period_text
                }
            })

            fields_14d = []
            if avg_temp_14d is not None:
                fields_14d.append({
                    'type': 'mrkdwn',
                    'text': f'*Average Temperature*\n{avg_temp_14d}{temp_unit}'
                })
            if min_temp_14d is not None:
                fields_14d.append({
                    'type': 'mrkdwn',
                    'text': f'*Min Temperature*\n{min_temp_14d}{temp_unit}'
                })
            if max_temp_14d is not None:
                fields_14d.append({
                    'type': 'mrkdwn',
                    'text': f'*Max Temperature*\n{max_temp_14d}{temp_unit}'
                })

            if fields_14d:
                blocks.append({
                    'type': 'section',
                    'fields': fields_14d
                })

        return self.send_message(
            text=f'Weather Report: {location}',
            blocks=blocks
        )

    def send_task_notification(
        self,
        task_name: str,
        status: str,
        message: str,
        details: Optional[Dict] = None
    ) -> bool:
        """
        Send a generic task notification to Slack.

        Args:
            task_name: Name of the task
            status: Status (success, failure, warning, info)
            message: Main message
            details: Optional dictionary of additional details to display

        Returns:
            bool: True if sent successfully, False otherwise
        """
        if not self.is_configured():
            logger.warning('Slack webhook not configured, skipping notification')
            return False

        # Color based on status
        color_map = {
            'success': '#36a64f',
            'failure': '#e74c3c',
            'warning': '#f39c12',
            'info': '#3498db'
        }
        color = color_map.get(status.lower(), '#95a5a6')

        # Status emoji
        emoji_map = {
            'success': '✅',
            'failure': '❌',
            'warning': '⚠️',
            'info': 'ℹ️'
        }
        emoji = emoji_map.get(status.lower(), '📋')

        blocks = [
            {
                'type': 'header',
                'text': {
                    'type': 'plain_text',
                    'text': f'{emoji} {task_name}',
                    'emoji': True
                }
            },
            {
                'type': 'section',
                'text': {
                    'type': 'mrkdwn',
                    'text': f'*Status:* {status.upper()}\n{message}'
                }
            }
        ]

        if details:
            detail_text = '\n'.join(
                f'*{k}:* {v}' for k, v in details.items()
            )
            blocks.append({
                'type': 'section',
                'text': {
                    'type': 'mrkdwn',
                    'text': detail_text
                }
            })

        return self.send_message(
            text=f'{emoji} {task_name}: {status}',
            blocks=blocks
        )


def send_slack_alert(
    location: str,
    alerts: List[str],
    temperature: float,
    temp_unit: str,
    wind_speed: float,
    wind_unit: str,
    condition: str,
    webhook_url: str = None
) -> bool:
    """
    Convenience function to send a weather alert to Slack.

    Args:
        location: City/location name
        alerts: List of alert messages
        temperature: Current temperature value
        temp_unit: Temperature unit (°C or °F)
        wind_speed: Current wind speed
        wind_unit: Wind speed unit (mph or km/h)
        condition: Weather condition description
        webhook_url: Override Slack webhook URL

    Returns:
        bool: True if sent successfully, False otherwise
    """
    notifier = SlackNotifier(webhook_url=webhook_url)
    return notifier.send_weather_alert(
        location=location,
        alerts=alerts,
        temperature=temperature,
        temp_unit=temp_unit,
        wind_speed=wind_speed,
        wind_unit=wind_unit,
        condition=condition
    )


def send_slack_report(
    location: str,
    avg_temp: float,
    min_temp: float,
    max_temp: float,
    current_temp: float,
    temp_unit: str,
    avg_wind: float,
    wind_unit: str,
    total_rain: float,
    observation_count: int,
    webhook_url: str = None,
    avg_temp_14d: Optional[float] = None,
    min_temp_14d: Optional[float] = None,
    max_temp_14d: Optional[float] = None,
    days_of_data: Optional[float] = None,
    predominant_weather: Optional[str] = None,
    avg_cloudiness: Optional[float] = None
) -> bool:
    """
    Convenience function to send a weather report to Slack.

    Args:
        location: City/location name
        avg_temp: Average temperature (48h)
        min_temp: Minimum temperature (48h)
        max_temp: Maximum temperature (48h)
        current_temp: Current temperature
        temp_unit: Temperature unit (°C or °F)
        avg_wind: Average wind speed
        wind_unit: Wind speed unit (mph or km/h)
        total_rain: Total rainfall
        observation_count: Number of observations in 48h period
        webhook_url: Override Slack webhook URL
        avg_temp_14d: Average temperature over 14 days (optional)
        min_temp_14d: Minimum temperature over 14 days (optional)
        max_temp_14d: Maximum temperature over 14 days (optional)
        days_of_data: Number of days with data (optional)
        predominant_weather: Most common weather_main value from 48h (optional)
        avg_cloudiness: Average cloud coverage percentage (optional)

    Returns:
        bool: True if sent successfully, False otherwise
    """
    notifier = SlackNotifier(webhook_url=webhook_url)
    return notifier.send_weather_report(
        location=location,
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
        avg_cloudiness=avg_cloudiness
    )
