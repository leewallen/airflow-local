# SMS Alerts Configuration Guide

This guide explains how to configure SMS alerts and weather statistics broadcast in the weather DAG.

## Overview

The weather DAG includes two SMS features:

1. **Alert SMS** - Sends emergency alerts when extreme conditions are detected
   - Freezing temperatures (< 32°F or < 0°C)
   - Extreme heat (> 104°F or > 40°C)
   - High winds (> 50 mph/kph)

2. **Broadcast SMS** - Sends weather statistics to recipients after each observation
   - Current temperature
   - 48-hour average, min, and max temperatures
   - Average wind speed
   - Total rainfall in last 4 hours

## Prerequisites

1. **Airflow running** with email configured (already set up in docker-compose)
2. **Phone numbers** with carrier information
3. **Internet connection** on Airflow server

## How It Works

The weather DAG sends SMS by:
1. Converting SMS to email format (e.g., `2025551234@tmomail.net`)
2. Using Airflow's built-in email functionality
3. Sending to carrier email-to-SMS gateways
4. Carriers convert email to SMS automatically

**No external credentials needed!** Airflow's email is already configured.

## Step 1: Set Airflow Variables

Configure SMS recipients and preferences. You can do this via the Airflow UI or CLI.

### Via Airflow CLI:

```bash
# SMS recipients (JSON format)
airflow variables set weather_sms_recipients '[
  {"phone": "2025551234", "provider": "verizon"},
  {"phone": "5551234567", "provider": "tmobile"},
  {"phone": "3105551234", "provider": "at&t"}
]'

# Temperature unit: 'celsius' or 'fahrenheit' (default: fahrenheit)
airflow variables set weather_temperature_unit "fahrenheit"

# Wind speed unit: 'mph' or 'kph' (default: mph)
airflow variables set weather_wind_speed_unit "mph"
```

### Via Airflow UI:

1. Go to http://localhost:8080
2. Navigate to Admin → Variables
3. Create the following variables:
   - **Key**: `weather_sms_recipients`
   - **Value**: `[{"phone": "2025551234", "provider": "verizon"}]`

   (Repeat for other variables)

## Step 2: Configure SMS Recipients

The SMS recipients list must be in JSON format with the following structure:

```json
[
  {"phone": "2025551234", "provider": "verizon"},
  {"phone": "5551234567", "provider": "tmobile"},
  {"phone": "3105551234", "provider": "at&t"}
]
```

### Supported Carriers

| Carrier | Provider Name | Email Gateway |
|---------|---------------|----------------|
| T-Mobile | `tmobile` | tmomail.net |
| AT&T | `at&t` | txt.att.net |
| Verizon | `verizon` | vtext.com |
| Sprint | `sprint` | messaging.sprintpcs.com |
| US Cellular | `uscc` | mms.uscc.net |

### Phone Number Format

Phone numbers should be without formatting:
- ✅ Correct: `2025551234`
- ❌ Incorrect: `202-555-1234` or `(202) 555-1234`

## Step 3: Temperature and Wind Speed Preferences

### Temperature Unit
```bash
airflow variables set weather_temperature_unit "fahrenheit"  # or "celsius"
```

- `fahrenheit` (default) - Shows temperatures like 72°F
- `celsius` - Shows temperatures like 22°C

Alert thresholds adjust automatically:
- **Cold Alert**: < 32°F or < 0°C
- **Heat Alert**: > 104°F or > 40°C

### Wind Speed Unit
```bash
airflow variables set weather_wind_speed_unit "mph"  # or "kph"
```

- `mph` (default) - Miles per hour
- `kph` - Kilometers per hour

Alert threshold for high winds: > 50 mph or kph

## Configuration Examples

### Example 1: US Setup (Fahrenheit, MPH)

```bash
# Set preferences
airflow variables set weather_temperature_unit "fahrenheit"
airflow variables set weather_wind_speed_unit "mph"

# Add recipients
airflow variables set weather_sms_recipients '[
  {"phone": "2025551234", "provider": "verizon"},
  {"phone": "5551234567", "provider": "tmobile"}
]'
```

### Example 2: Metric Setup (Celsius, KPH)

```bash
# Set preferences
airflow variables set weather_temperature_unit "celsius"
airflow variables set weather_wind_speed_unit "kph"

# Add recipients
airflow variables set weather_sms_recipients '[
  {"phone": "33612345678", "provider": "tmobile"}
]'
```

## Testing the Configuration

### Test 1: Check Variables are Set

```bash
airflow variables list | grep weather_
```

Should show:
```
weather_sms_recipients | [{"phone": "2025551234", "provider": "verizon"}]
weather_temperature_unit | fahrenheit
weather_wind_speed_unit | mph
```

### Test 2: Trigger DAG Manually

1. Go to Airflow UI → DAGs → `fetch_weather_data`
2. Click "Trigger DAG"
3. Wait for completion
4. Check DAG run logs for SMS messages

### Test 3: Check Task Logs

1. Click the completed DAG run
2. View logs for:
   - `send_alert_sms` - Check if alerts were sent
   - `broadcast_weather_stats` - Check if stats were sent

Example successful log:
```
[2024-11-30 10:31:23] SMS sent to 2025551234 (verizon): Weather Alert
[2024-11-30 10:31:24] SMS sent to 5551234567 (tmobile): Weather Stats
```

## Troubleshooting

### "No SMS recipients configured"

**Cause**: `weather_sms_recipients` not set

**Solution**:
```bash
airflow variables set weather_sms_recipients '[{"phone": "2025551234", "provider": "verizon"}]'
```

### SMS Not Received

**Possible causes**:

1. **Wrong carrier** - SMS sent to wrong carrier gateway
   - Solution: Verify phone number and carrier match in variable

2. **Wrong phone format** - Phone number has formatting
   - Solution: Use format `2025551234` (no dashes or parentheses)

3. **Rate limiting** - Too many SMS sent too quickly
   - Solution: Only send 1-3 SMS per minute per number

4. **Carrier filtering** - Carrier blocking automated messages
   - Solution: Add sender email to contacts on recipient phone

### Check Airflow Email Configuration

If SMS aren't being sent, verify Airflow email is working:

```bash
# Check docker-compose for mail service
cat infrastructure/docker/docker-compose.yml | grep -A10 "mailhog"

# You should see a mailhog or postfix service
```

SMS uses the same email configuration as Airflow's built-in alerts.

## Alert Thresholds

Alerts are sent when any of these conditions are met:

### Cold Alert
- **Fahrenheit**: Temperature < 32°F
- **Celsius**: Temperature < 0°C

### Heat Alert
- **Fahrenheit**: Temperature > 104°F
- **Celsius**: Temperature > 40°C

### Wind Alert
- **Either unit**: Wind speed > 50 (mph or kph)

To modify thresholds, edit `dags/example-01/weather_dag.py` and adjust the condition values in `send_alert_sms()`.

## SMS Message Format

### Alert SMS Format

```
⚠️ COLD ALERT: 28°F - Freezing conditions!
🌡️ HEAT ALERT: 106°F - Extreme heat!
💨 WIND ALERT: 65 mph - High winds!
```

### Broadcast SMS Format

```
Weather Stats (Last 48h):

Current: 45°F
Avg: 52°F
Min: 38°F
Max: 58°F
Avg Wind: 12 mph
Rain (4h): 2.5mm
```

## Security & Privacy

⚠️ **Important Notes:**

1. **Phone numbers are sensitive** - SMS sends to real phones
   - Only add trusted recipients
   - Verify numbers are correct before enabling broadcast

2. **Airflow email account** - Uses docker-compose email service
   - No credentials to manage
   - Email service already configured

3. **Rate limits** - Carriers may block frequent messages
   - SMS alerts (~5 per day) = fine
   - Broadcast stats (~6 per day) = fine
   - Hundreds per day = likely to be blocked

4. **Carrier filtering** - Some carriers filter automated SMS
   - May help if you get no SMS from sender email

## Disabling SMS Features

To disable SMS alerts or broadcast:

### Option 1: Clear Recipients
```bash
airflow variables set weather_sms_recipients '[]'
```

### Option 2: Edit DAG
Comment out or remove the alert/broadcast task calls in `dags/example-01/weather_dag.py`:
```python
# Comment these out to disable:
# fetch_weather_data >> transform_data >> insert_data >> [alert_task, broadcast_task]

# Use instead:
fetch_weather_data >> transform_data >> insert_data
```

## See Also

- [Weather DAG Documentation](../dags/example-01/README.md)
- [SMS Quick Start](SMS-QUICK-START.md)
- [Airflow Variables Documentation](https://airflow.apache.org/docs/apache-airflow/stable/concepts/variables.html)
- [Carrier SMS Gateways](https://www.lifewire.com/sms-email-addresses-gateways-3438825)
