# Weather DAG - SMS Alerts and Broadcast Update

## Summary of Changes

Enhanced the weather DAG (`dags/example-01/weather_dag.py`) with SMS alerting and weather statistics broadcast capabilities.

## New Features Added

### 1. Email-to-SMS Alerting
Automatically sends SMS alerts when extreme weather conditions are detected.

**Alert Conditions:**
- 🥶 **Freezing Alert**: Temperature < 32°F (0°C)
- 🔥 **Heat Alert**: Temperature > 104°F (40°C)
- 💨 **Wind Alert**: Wind speed > 50 mph (kph)

**Example Alert Messages:**
```
⚠️ COLD ALERT: 28°F - Freezing conditions!
🌡️ HEAT ALERT: 106°F - Extreme heat!
💨 WIND ALERT: 65 mph - High winds!
```

### 2. Weather Statistics Broadcast
Sends current and historical weather statistics to configured recipients.

**Statistics Included:**
- Current temperature
- 48-hour average temperature
- 48-hour minimum temperature (with timestamp)
- 48-hour maximum temperature (with timestamp)
- Average wind speed
- Total rainfall in last 4 hours

**Example Broadcast Message:**
```
Weather Stats (Last 48h):

Current: 45°F
Avg: 52°F
Min: 38°F
Max: 58°F
Avg Wind: 12 mph
Rain (4h): 2.5mm
```

### 3. Temperature Unit Preference
Configure whether temperatures display in Fahrenheit or Celsius.

**Configuration:**
```bash
airflow variables set weather_temperature_unit "fahrenheit"  # or "celsius"
```

- **fahrenheit**: Displays as °F (e.g., 72°F)
- **celsius**: Displays as °C (e.g., 22°C)
- Alert thresholds adjust automatically

### 4. Wind Speed Unit Preference
Configure whether wind speeds display in MPH or KPH.

**Configuration:**
```bash
airflow variables set weather_wind_speed_unit "mph"  # or "kph"
```

- **mph**: Miles per hour (default, e.g., 12 mph)
- **kph**: Kilometers per hour (e.g., 19 kph)

## Code Changes

### New Helper Functions

**Unit Conversion Functions:**
- `kelvin_to_celsius()` - Convert temperature from Kelvin to Celsius
- `kelvin_to_fahrenheit()` - Convert temperature from Kelvin to Fahrenheit
- `mps_to_mph()` - Convert wind speed from m/s to miles per hour
- `mps_to_kph()` - Convert wind speed from m/s to kilometers per hour

**Unit Preference Functions:**
- `get_temperature_value()` - Returns temperature in configured unit
- `get_temperature_unit_symbol()` - Returns °C or °F
- `get_wind_speed_value()` - Returns wind speed in configured unit
- `get_wind_speed_unit_symbol()` - Returns "mph" or "km/h"

**SMS Sending Function:**
- `send_sms_via_email()` - Sends SMS via Gmail email-to-SMS gateway
  - Supports multiple carriers (Verizon, T-Mobile, AT&T, Sprint, US Cellular)
  - Uses Gmail SMTP for sending

### New DAG Tasks

**Task 4: send_alert_sms**
- Checks current weather conditions
- Sends SMS alerts to configured recipients if thresholds exceeded
- Runs after data is inserted into database
- Respects configured temperature and wind speed units

**Task 5: broadcast_weather_stats**
- Queries weather statistics from last 48 hours
- Sends formatted stats to all configured recipients
- Converts units based on preferences
- Runs after data is inserted into database

### New DAG Variables (Configuration)

| Variable | Type | Default | Purpose |
|----------|------|---------|---------|
| `openweather_api_key` | String | (required) | OpenWeatherMap API key |
| `weather_temperature_unit` | String | `fahrenheit` | Temperature display unit |
| `weather_wind_speed_unit` | String | `mph` | Wind speed display unit |
| `weather_sms_recipients` | JSON | `[]` | SMS recipient list |
| `gmail_address` | String | (optional) | Gmail account for sending SMS |
| `gmail_app_password` | String | (optional) | Gmail app password |

### Task Dependency Changes

**Before:**
```python
fetch_weather_data >> transform_data >> insert_data
```

**After:**
```python
fetch_weather_data >> transform_data >> insert_data >> [alert_task, broadcast_task]
```

Both SMS tasks run in parallel after data insertion.

## Configuration Setup

### Quick Setup (5 minutes)

1. **Get Gmail App Password**
   - Visit: https://myaccount.google.com/apppasswords
   - Generate new app password

2. **Set Airflow Variables**
   ```bash
   # Gmail credentials
   airflow variables set gmail_address "your_email@gmail.com"
   airflow variables set gmail_app_password "xxxx xxxx xxxx xxxx"

   # Preferences
   airflow variables set weather_temperature_unit "fahrenheit"
   airflow variables set weather_wind_speed_unit "mph"

   # Recipients
   airflow variables set weather_sms_recipients '[
     {"phone": "2025551234", "provider": "verizon"},
     {"phone": "5551234567", "provider": "tmobile"}
   ]'
   ```

3. **Trigger DAG**
   - Go to Airflow UI → `fetch_weather_data` → Trigger DAG

## Documentation Files Created/Updated

### New Files:
- **`docs/sms-alerts-setup.md`** - Comprehensive SMS configuration guide
- **`docs/SMS-QUICK-START.md`** - 5-minute quick start guide
- **`docs/WEATHER-DAG-SMS-UPDATES.md`** - This file

### Updated Files:
- **`dags/example-01/README.md`** - Added SMS tasks and configuration sections

## Carrier Support

| Carrier | Provider Name | Gateway |
|---------|---------------|---------|
| T-Mobile | `tmobile` | tmomail.net |
| Verizon | `verizon` | vtext.com |
| AT&T | `at&t` | txt.att.net |
| Sprint | `sprint` | messaging.sprintpcs.com |
| US Cellular | `uscc` | mms.uscc.net |

## SMS Message Format

Phone numbers should be in format: `2025551234` (no dashes or formatting)

Recipients are specified as JSON objects:
```json
[
  {"phone": "2025551234", "provider": "verizon"},
  {"phone": "5551234567", "provider": "tmobile"}
]
```

## Security Notes

⚠️ **Important:**

1. **Gmail App Password** - Treat as sensitive credential
   - Use app password, not main password
   - Store securely in Airflow Variables
   - Don't commit to git

2. **Rate Limiting** - Carriers limit SMS frequency
   - Alert SMS (~5 per day) = fine
   - Broadcast stats (~6 per day) = fine
   - Hundreds per day = will be blocked

3. **Email Gateway** - Uses carrier email-to-SMS addresses
   - Requires knowing recipient's carrier
   - More reliable than direct API for small volumes
   - No per-message cost (uses Gmail, which is free)

## Testing

### Verify Configuration
```bash
# Check variables are set
airflow variables list | grep weather_
airflow variables list | grep gmail_
```

### Trigger Manual Run
1. Go to Airflow UI
2. Find `fetch_weather_data` DAG
3. Click "Trigger DAG"
4. Check logs for `send_alert_sms` and `broadcast_weather_stats` tasks

### Check Logs
1. Click completed DAG run
2. View task logs
3. Look for messages like:
   ```
   SMS sent to 2025551234 (verizon): Weather Alert
   Broadcast complete: 2/2 SMS sent successfully
   ```

## Troubleshooting

### SMS Not Received
- Check phone number format (no dashes)
- Verify carrier matches provider in configuration
- Ensure Gmail credentials are correct
- Check Airflow logs for error messages

### "Gmail credentials not configured"
```bash
airflow variables set gmail_address "your_email@gmail.com"
airflow variables set gmail_app_password "xxxx xxxx xxxx xxxx"
```

### No SMS Recipients Configured
```bash
airflow variables set weather_sms_recipients '[{"phone": "2025551234", "provider": "verizon"}]'
```

## Disabling SMS Features

To disable SMS alerts and broadcast:

```bash
# Clear recipients
airflow variables set weather_sms_recipients '[]'

# Or remove Gmail credentials
airflow variables delete gmail_address
airflow variables delete gmail_app_password
```

## Performance Impact

- **Alert Check**: ~100ms (simple condition evaluation)
- **Database Query**: ~500ms (48-hour stats from database)
- **SMS Sending**: ~1-2 seconds per recipient (Gmail SMTP)

Total additional time per DAG run: ~3-5 seconds

## Future Enhancements

Possible improvements:
- Multiple location support (send different stats for each location)
- Customizable alert thresholds per recipient
- Twilio integration (paid, but more reliable)
- Scheduled daily stats (e.g., morning weather summary)
- Weather change alerts (e.g., "temperature dropping 20°F")
- Text-based commands (e.g., reply to SMS for latest conditions)

## References

- [SMS Alerts Setup Guide](sms-alerts-setup.md)
- [SMS Quick Start](SMS-QUICK-START.md)
- [Weather DAG README](../dags/example-01/README.md)
- [Airflow Variables](https://airflow.apache.org/docs/apache-airflow/stable/concepts/variables.html)
- [Gmail App Passwords](https://support.google.com/accounts/answer/185833)
