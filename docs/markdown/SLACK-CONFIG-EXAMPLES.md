# Slack Configuration Examples

This document provides various configuration scenarios and examples.

## Basic Configurations

### Configuration 1: Single Channel for All Notifications

**Use Case**: All Slack messages go to #airflow-notifications

**Steps**:
1. Create one webhook for #airflow-notifications
2. Set webhook URL in configuration

**.env file**:
```bash
SLACK_WEBHOOK_URL=https://hooks.slack.com/services/T00000000/B00000000/XXXXXXXXXXXXXXXXXXXX
```

**Or Airflow Variable**:
- Key: `slack_webhook_url`
- Value: `https://hooks.slack.com/services/T00000000/B00000000/XXXXXXXXXXXXXXXXXXXX`

### Configuration 2: Separate Channels (Alerts vs Reports)

**Use Case**: Alerts go to #critical-alerts, reports go to #weather-reports

**Steps**:
1. Create webhook for #critical-alerts
2. Create webhook for #weather-reports
3. Modify DAG to use separate webhooks

**Modified weather_dag.py**:
```python
# Add these variables
SLACK_ALERT_WEBHOOK = Variable.get('slack_webhook_url_alerts', default_var='')
SLACK_REPORT_WEBHOOK = Variable.get('slack_webhook_url_reports', default_var='')

# In send_alert_email() function:
send_slack_alert(
    location=location,
    alerts=slack_alerts,
    temperature=temp,
    temp_unit=temp_unit,
    wind_speed=wind_speed,
    wind_unit=wind_unit,
    condition=condition,
    webhook_url=SLACK_ALERT_WEBHOOK if SLACK_ALERT_WEBHOOK else None
)

# In broadcast_weather_stats() function:
send_slack_report(
    location=location,
    # ... other parameters ...
    webhook_url=SLACK_REPORT_WEBHOOK if SLACK_REPORT_WEBHOOK else None
)
```

**Airflow Variables to Create**:
- `slack_webhook_url_alerts` → webhook for #critical-alerts
- `slack_webhook_url_reports` → webhook for #weather-reports

### Configuration 3: Development vs Production

**Use Case**: Different channels for dev and prod environments

**Steps**:
1. Create webhooks for dev and prod channels
2. Use environment variable to select webhook

**docker-compose.yml**:
```yaml
environment:
  <<: *airflow-common-env
  ENVIRONMENT: development
  SLACK_WEBHOOK_URL: ${SLACK_WEBHOOK_URL_DEV}
```

**Or in .env**:
```bash
# Development
SLACK_WEBHOOK_URL=https://hooks.slack.com/services/T00000000/B00000000/DEV_XXXX

# Production (use when deploying)
# SLACK_WEBHOOK_URL=https://hooks.slack.com/services/T00000000/B00000000/PROD_XXXX
```

## Advanced Configurations

### Configuration 4: Selective Alerts Only

**Use Case**: Only send CRITICAL alerts to Slack, not all alerts

**Modified weather_dag.py**:
```python
# Define alert severity levels
CRITICAL_ALERTS_TO_SLACK = True  # Only send critical ones to Slack

# In send_alert_email():
if alerts and CRITICAL_ALERTS_TO_SLACK:
    # Only send critical alerts to Slack
    critical_alerts = [a for a in alerts if 'CRITICAL' in a]
    if critical_alerts:
        send_slack_alert(
            location=location,
            alerts=critical_alerts,
            # ... other parameters ...
        )
```

### Configuration 5: Conditional Alerts Based on Time

**Use Case**: Send alerts to Slack during business hours only

**Modified weather_dag.py**:
```python
from datetime import datetime

def is_business_hours():
    """Check if current time is during business hours (9-5)."""
    now = datetime.now()
    # Mon-Fri, 9am-5pm
    return now.weekday() < 5 and 9 <= now.hour < 17

# In send_alert_email():
if alerts:
    # Send email always
    send_email_notification(ALERT_RECIPIENTS, 'Weather Alert', html_content)

    # Send Slack only during business hours
    if is_business_hours():
        send_slack_alert(
            location=location,
            alerts=slack_alerts,
            # ... other parameters ...
        )
```

### Configuration 6: Multiple DAGs Sending to Slack

**Use Case**: Multiple DAGs use Slack notifications

**Custom shared module** (`dags/common/slack_helpers.py`):
```python
"""Shared Slack helpers for all DAGs."""

from common.slack_notifications import SlackNotifier
from airflow.models import Variable

def get_slack_notifier(webhook_var_name='slack_webhook_url'):
    """Get configured Slack notifier."""
    webhook_url = Variable.get(webhook_var_name, default_var='')
    return SlackNotifier(webhook_url=webhook_url)

def send_dag_alert(dag_name, message, status='warning'):
    """Send alert for any DAG."""
    notifier = get_slack_notifier()
    return notifier.send_task_notification(
        task_name=dag_name,
        status=status,
        message=message
    )
```

**Usage in multiple DAGs**:
```python
from common.slack_helpers import send_dag_alert

# In your DAG:
try:
    # do work
except Exception as e:
    send_dag_alert('my_dag', f'Failed: {str(e)}', status='failure')
    raise
```

### Configuration 7: Alert Thresholds from Airflow Variables

**Use Case**: Adjust alert thresholds without code changes

**Airflow Variables**:
- `weather_cold_threshold` → -10 (°C)
- `weather_heat_threshold` → 45 (°C)
- `weather_wind_threshold` → 60 (mph)

**Modified weather_dag.py**:
```python
# Get thresholds from variables
COLD_THRESHOLD = Variable.get('weather_cold_threshold', default_var=0, deserialize_json=False)
HEAT_THRESHOLD = Variable.get('weather_heat_threshold', default_var=40, deserialize_json=False)
WIND_THRESHOLD = Variable.get('weather_wind_threshold', default_var=50, deserialize_json=False)

def send_alert_email(**context):
    # Use custom thresholds
    if TEMPERATURE_UNIT.lower() == 'celsius' and temp < float(COLD_THRESHOLD):
        alerts.append(f'Cold alert: {temp}°C below threshold of {COLD_THRESHOLD}°C')

    # ... similar for heat and wind ...
```

### Configuration 8: Slack Integration with Retry Logic

**Use Case**: Retry failed Slack notifications

**Custom task in DAG**:
```python
from common.slack_notifications import SlackNotifier
from airflow.operators.python import PythonOperator
from airflow.utils.decorators import apply_defaults
import time

def send_slack_with_retry(webhook_url, message, max_retries=3):
    """Send Slack message with retry logic."""
    notifier = SlackNotifier(webhook_url=webhook_url)

    for attempt in range(max_retries):
        try:
            if notifier.send_message(message):
                logger.info(f'Slack message sent on attempt {attempt + 1}')
                return True
        except Exception as e:
            logger.warning(f'Attempt {attempt + 1} failed: {e}')
            if attempt < max_retries - 1:
                time.sleep(5)  # Wait 5 seconds before retry

    logger.error(f'Failed to send Slack message after {max_retries} attempts')
    return False

# In your DAG:
slack_task = PythonOperator(
    task_id='send_slack_notification',
    python_callable=send_slack_with_retry,
    op_kwargs={
        'webhook_url': SLACK_WEBHOOK_URL,
        'message': 'Critical alert'
    },
    dag=dag
)
```

## Environment-Based Configuration

### Using Multiple .env Files

**Structure**:
```
infrastructure/docker/
├── .env
├── .env.dev
├── .env.prod
└── docker-compose.yml
```

**Load appropriate .env**:
```bash
# Development
docker-compose --env-file .env.dev up -d

# Production
docker-compose --env-file .env.prod up -d
```

**Content of .env.dev**:
```bash
SLACK_WEBHOOK_URL=https://hooks.slack.com/services/T00000000/B00000000/DEV_XXXX
AIRFLOW__CORE__LOAD_EXAMPLES=false
```

**Content of .env.prod**:
```bash
SLACK_WEBHOOK_URL=https://hooks.slack.com/services/T00000000/B00000000/PROD_XXXX
AIRFLOW__CORE__LOAD_EXAMPLES=false
```

## Testing Configurations

### Test 1: Verify Webhook Configuration

```bash
# Check environment variable is set
docker-compose exec airflow-scheduler printenv | grep SLACK

# Or check Airflow variable
docker-compose exec airflow-scheduler airflow variables get slack_webhook_url
```

### Test 2: Manual Message Send

```bash
# Test webhook with curl
curl -X POST https://hooks.slack.com/services/T.../B.../XXX \
  -H 'Content-Type: application/json' \
  -d '{"text":"Test from Airflow configuration"}'
```

### Test 3: Verify DAG Can Import Module

```bash
# Test DAG parsing
docker-compose exec airflow-scheduler airflow dags list-runs -d fetch_weather_data

# Or test imports
docker-compose exec airflow-scheduler python -c "from common.slack_notifications import SlackNotifier; print('OK')"
```

### Test 4: Dry Run DAG

```bash
# Run DAG in test mode (without executing tasks)
docker-compose exec airflow-scheduler airflow dags test fetch_weather_data 2024-01-01
```

## Troubleshooting Configuration Issues

### Issue: Variable not found

```python
# Better approach with defaults
SLACK_WEBHOOK_URL = Variable.get(
    'slack_webhook_url',
    default_var='',
    deserialize_json=False
)

# Check if configured
if SLACK_WEBHOOK_URL:
    # Use Slack
else:
    logger.info('Slack not configured')
```

### Issue: Environment variable not accessible in container

```yaml
# In docker-compose.yml, ensure variable is in service environment:
airflow-scheduler:
  environment:
    <<: *airflow-common-env
    SLACK_WEBHOOK_URL: ${SLACK_WEBHOOK_URL}  # Add this line
```

### Issue: Different webhook per task

```python
# Create separate tasks with different webhooks
alert_task = PythonOperator(
    task_id='send_slack_alert',
    python_callable=send_alert_email,
    op_kwargs={'webhook_url': SLACK_ALERT_WEBHOOK},
    dag=dag
)

report_task = PythonOperator(
    task_id='send_slack_report',
    python_callable=broadcast_weather_stats,
    op_kwargs={'webhook_url': SLACK_REPORT_WEBHOOK},
    dag=dag
)
```

## Best Practices

1. **Use environment variables** for sensitive data (webhook URLs)
2. **Validate configuration** at DAG import time:
   ```python
   if SLACK_WEBHOOK_URL:
       logger.info('Slack notifications enabled')
   else:
       logger.warning('Slack notifications disabled - webhook not configured')
   ```

3. **Log webhook usage** for debugging:
   ```python
   logger.info(f'Sending Slack notification via webhook')
   ```

4. **Test configuration** before production deployment

5. **Document your setup** for team members

6. **Rotate webhook URLs** regularly for security

7. **Monitor Slack channel** for message delivery issues

## References

- [Slack Webhook Documentation](https://api.slack.com/messaging/webhooks)
- [Airflow Variables Documentation](https://airflow.apache.org/docs/apache-airflow/stable/concepts/variables.html)
- [Docker Compose Environment Variables](https://docs.docker.com/compose/environment-variables/)
