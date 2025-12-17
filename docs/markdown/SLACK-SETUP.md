# Slack Integration Setup Guide

This guide explains how to configure Apache Airflow to send weather alerts and reports to Slack via incoming webhooks.

## Table of Contents

1. [Overview](#overview)
2. [Creating a Slack Incoming Webhook](#creating-a-slack-incoming-webhook)
3. [Configuration](#configuration)
4. [Usage](#usage)
5. [Message Examples](#message-examples)
6. [Troubleshooting](#troubleshooting)

## Overview

The Airflow setup includes Slack integration for:
- **Weather Alerts**: Triggered when extreme weather conditions are detected (extreme cold, heat, or wind)
- **Weather Reports**: Regular 48-hour weather statistics summaries

Slack integration uses **incoming webhooks**, which are simple HTTP endpoints that allow external applications to post messages to Slack channels without requiring authentication tokens.

### Features

- **Rich Message Formatting**: Uses Slack Block Kit for visually formatted messages
- **Automatic Fallback**: Works gracefully when webhook URL is not configured
- **No Polling**: Messages are sent directly via webhook (no rate limiting)
- **Easy Deployment**: Single environment variable configuration

## Creating a Slack Incoming Webhook

### Step 1: Create a Slack App

1. Go to [Slack API](https://api.slack.com/apps)
2. Click **Create New App**
3. Select **From scratch**
4. Enter an app name (e.g., "Airflow Weather Alerts")
5. Select your workspace
6. Click **Create App**

### Step 2: Enable Incoming Webhooks

1. In your app settings, go to **Incoming Webhooks** (in the left sidebar)
2. Toggle **Activate Incoming Webhooks** to **On**
3. Click **Add New Webhook to Workspace**
4. Select the channel where you want messages posted (e.g., #airflow-alerts)
5. Click **Allow**
6. Copy the **Webhook URL** - you'll need this in the next steps

The webhook URL looks like:
```
https://hooks.slack.com/services/T00000000/B00000000/XXXXXXXXXXXXXXXXXXXX
```

### Step 3: (Optional) Customize Your App

1. Go to **Basic Information**
2. Under **Display Information**, you can:
   - Add an app name (e.g., "Airflow Weather Bot")
   - Add an app icon
   - Add a description

## Configuration

### Option 1: Using Environment Variable (Recommended)

Edit `.env` file in `infrastructure/docker/`:

```bash
SLACK_WEBHOOK_URL=https://hooks.slack.com/services/T00000000/B00000000/XXXXXXXXXXXXXXXXXXXX
```

Then restart your Airflow containers:

```bash
docker-compose down
docker-compose up -d
```

### Option 2: Using Airflow Variables (UI)

1. Open Airflow web UI (http://localhost:8080)
2. Go to **Admin** → **Variables**
3. Click **Create**
4. Set the following:
   - **Key**: `slack_webhook_url`
   - **Value**: `https://hooks.slack.com/services/T00000000/B00000000/XXXXXXXXXXXXXXXXXXXX`
5. Click **Save**

### Option 3: Using Airflow Variables (CLI)

From inside an Airflow container or with Airflow CLI configured:

```bash
airflow variables set slack_webhook_url https://hooks.slack.com/services/T00000000/B00000000/XXXXXXXXXXXXXXXXXXXX
```

## Usage

### Weather Alerts

Alerts are automatically sent to Slack when extreme weather conditions are detected:

- **Cold Alert**: Temperature < 0°C (32°F)
- **Heat Alert**: Temperature > 40°C (104°F)
- **Wind Alert**: Wind speed > 50 mph (80 km/h)

The alert message includes:
- Alert type and description
- Current temperature
- Wind speed
- Weather conditions
- Location

### Weather Reports

Reports are sent as part of the `broadcast_weather_stats` task and include:

- 48-hour weather summary
- Current, average, min, and max temperatures
- Average wind speed
- Total rainfall
- Number of observations

### Manual Testing

You can test the Slack integration manually by running the weather DAG:

1. Open Airflow Web UI (http://localhost:8080)
2. Navigate to the `fetch_weather_data` DAG
3. Click the **Trigger DAG** button (play icon)
4. Monitor the DAG run
5. Check your Slack channel for messages

Or use the command line:

```bash
airflow dags trigger fetch_weather_data
```

## Message Examples

### Weather Alert Message

```
⚠️ Weather Alert - Seattle

Extreme Weather Conditions Detected

• ❄️ COLD ALERT: -5°C - Freezing conditions!
• 🌪️ WIND ALERT: 60 mph - High winds!

Temperature: -5°C
Wind Speed: 60 mph
Conditions: Snow
Location: Seattle
```

### Weather Report Message

```
📊 Weather Report - Seattle

48-Hour Weather Summary

Current Temperature: 15°C
Average Temperature: 12°C
Min Temperature: 5°C
Max Temperature: 18°C
Average Wind Speed: 12 mph
Total Rainfall: 0 in
Observations: 12 data points
```

## Configuration for Different Channels

If you want to send alerts and reports to different channels, you'll need to create separate webhooks:

1. Create a new webhook for alerts (e.g., #critical-alerts)
2. Create a new webhook for reports (e.g., #weather-reports)
3. Create Airflow variables:
   - `slack_webhook_url_alerts` - for weather alerts
   - `slack_webhook_url_reports` - for weather reports
4. Update the DAG code to use the appropriate webhook URL for each task

Example:
```python
SLACK_ALERT_WEBHOOK = Variable.get('slack_webhook_url_alerts', default_var='')
SLACK_REPORT_WEBHOOK = Variable.get('slack_webhook_url_reports', default_var='')
```

## Troubleshooting

### Messages Not Appearing

1. **Check webhook URL**: Verify the webhook URL is correct
   - Copy-paste directly from Slack API page
   - Ensure no spaces or extra characters

2. **Check permissions**:
   - Verify the webhook was created for the correct channel
   - Check that the bot has permission to post in the channel

3. **Check logs**:
   ```bash
   docker-compose logs airflow-scheduler
   ```
   Look for errors mentioning "Slack" or "webhook"

4. **Test webhook manually**:
   ```bash
   curl -X POST https://hooks.slack.com/services/T00000000/B00000000/XXXXXXXXXXXXXXXXXXXX \
     -H 'Content-Type: application/json' \
     -d '{"text":"Test message"}'
   ```
   You should see the message in Slack

### DAG Not Triggering

1. Check that the DAG is enabled and unpaused
2. Verify the schedule interval
3. Check for DAG parsing errors in logs

### Configuration Not Being Picked Up

1. If using `.env` file: Restart Docker containers
2. If using Airflow Variables: The changes should be immediate, but you can refresh the Airflow UI
3. Check the DAG code to ensure it's reading the correct variable name

### Network Issues

If Airflow cannot reach Slack:

1. Check internet connectivity from the container
2. Verify firewall rules allow outbound HTTPS (port 443)
3. Check if a proxy is required

## Advanced Configuration

### Custom Message Formatting

The Slack notification module supports custom Block Kit formatting. To modify message appearance, edit `/dags/common/slack_notifications.py` and update the `blocks` parameter in the message methods.

See [Slack Block Kit Documentation](https://api.slack.com/block-kit) for more options.

### Conditional Alerts

You can modify the weather DAG to add custom alert conditions. Edit the `send_alert_email` function in `/dags/example-01/weather_dag.py` to add or modify alert thresholds.

### Integration with Other Services

The `SlackNotifier` class can be used in any DAG for custom notifications:

```python
from common.slack_notifications import send_slack_alert

# Send custom alert
send_slack_alert(
    location="New York",
    alerts=["Custom alert message"],
    temperature=25,
    temp_unit="°C",
    wind_speed=15,
    wind_unit="mph",
    condition="Partly Cloudy"
)
```

## Revoking Access

If you need to disable Slack integration:

1. Go to [Slack API](https://api.slack.com/apps)
2. Select your Airflow app
3. Go to **Settings** → **Basic Information**
4. Click **Delete this app** and confirm

Alternatively, just remove the webhook URL from your Airflow configuration, and no messages will be sent.

## Best Practices

1. **Use appropriate channels**:
   - Alerts → #critical or #airflow-alerts
   - Reports → #weather-reports or #data-team

2. **Manage alert fatigue**:
   - Adjust alert thresholds to avoid too many notifications
   - Review and update thresholds based on your needs

3. **Secure your webhook URL**:
   - Don't commit webhook URLs to version control
   - Use environment variables or secrets management
   - Rotate webhook URLs periodically

4. **Monitor integration health**:
   - Check Slack regularly for messages
   - Review Airflow logs for delivery errors
   - Test manually if you haven't seen alerts

## References

- [Slack Incoming Webhooks Documentation](https://api.slack.com/messaging/webhooks)
- [Slack Block Kit Documentation](https://api.slack.com/block-kit)
- [Apache Airflow Documentation](https://airflow.apache.org/)
