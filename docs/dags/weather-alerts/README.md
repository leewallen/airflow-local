# Unified Weather Alerts

This Airflow DAG provides unified weather alerting through both Slack (for extreme conditions) and Philips Hue smart lights (for weather conditions).

## Overview

The `weather_alerts` DAG analyzes 14 days of weather observations and provides dual notification channels:

### Slack Alerts (Extreme Conditions)
- **Cold Alert ❄️**: When temperature drops below 32°F
- **Heat Alert 🔥**: When temperature exceeds 104°F
- **Wind Alert 🌪️**: When wind speed exceeds 50 mph

### Hue Light Alerts (Visual Indicators)
- **Rain Alert (Blue)**: Flashes when rain is detected in the last hour
- **Snow Alert (Purple)**: Flashes when snow is detected in the last hour
- **Heat Alert (Red)**: Flashes when temperature exceeds 95°F
- **Air Quality Alert (Yellow)**: Flashes when air quality index becomes unhealthy (future)

## How It Works

### Task Flow

```
query_14day_weather
    ├── analyze_weather_alerts → send_unified_alerts
    └── create_weather_visualizations
```

1. **query_14day_weather**: Queries the last 14 days of weather observations from DuckDB
2. **analyze_weather_alerts**: Evaluates both extreme conditions (for Slack) and regular conditions (for Hue)
3. **send_unified_alerts**: Sends Slack messages for extreme conditions AND flashes Hue lights for weather conditions
4. **create_weather_visualizations**: Generates 12 charts showing weather trends and patterns (runs in parallel)

### Schedule

- **Interval**: Daily at specific times
- **Times**: 9:00 AM, 12:00 PM, 3:00 PM, 6:00 PM Pacific Time
- **Active Window**: Only runs between 9 AM - 9 PM Pacific (outside this window, tasks are skipped)
- **Reason**: DAG consolidates both Slack and Hue alerting for unified weather monitoring

## Configuration

### Airflow Variables

Configure these Airflow Variables to enable Hue integration. Set them via the Airflow UI or CLI:

#### Required Variables

- **`hue_bridge_ip`**: IP address of your Philips Hue bridge
  - Example: `10.0.0.123`
  - Default: Uses `HUE_BRIDGE_IP` environment variable if set

- **`hue_api_key`**: Your Philips Hue API key/username
  - Example: `fakeapikeyfakeapikey`
  - Default: Uses `HUE_API_KEY` environment variable if set
  - **Note**: Uses HTTP on port 80 (not HTTPS)

#### Light Selection (choose one approach)

**Option A: Individual Lights** (recommended for flexibility)
- **`hue_light_ids`**: Comma-separated list of light IDs
  - Example: `"1,2,3"` (for lights 1, 2, and 3)
  - Leave empty to use group mode instead

**Option B: Light Group** (for controlling entire rooms)
- **`hue_group_id`**: ID of a group in your Hue setup
  - Example: `"1"` (for group 1)
  - Used only if `hue_light_ids` is empty

### Setting Variables via CLI

```bash
# Individual lights approach
docker exec airflow-webserver airflow variables set hue_bridge_ip "10.0.0.123"
docker exec airflow-webserver airflow variables set hue_api_key "YOUR_API_KEY"
docker exec airflow-webserver airflow variables set hue_light_ids "1,2,3"
docker exec airflow-webserver airflow variables set hue_group_id ""

# OR group approach
docker exec airflow-webserver airflow variables set hue_bridge_ip "10.0.0.123"
docker exec airflow-webserver airflow variables set hue_api_key "YOUR_API_KEY"
docker exec airflow-webserver airflow variables set hue_light_ids ""
docker exec airflow-webserver airflow variables set hue_group_id "1"
```

### Setting Variables via Airflow UI

1. Navigate to Admin → Variables
2. Create or update the following variables:
   - `hue_bridge_ip`
   - `hue_api_key`
   - `hue_light_ids` (or use `hue_group_id`)
   - `hue_group_id` (if using group mode)

## Alert Thresholds

### Slack Alert Thresholds (Extreme Conditions)

| Alert | Condition | Value |
|-------|-----------|-------|
| Cold | `temperature < 32` | Fahrenheit (°F) |
| Heat | `temperature > 104` | Fahrenheit (°F) |
| Wind | `wind_speed > 50` | Miles per hour (mph) |

### Hue Light Alert Thresholds (Visual Indicators)

| Alert | Condition | Value |
|-------|-----------|-------|
| Rain | `rain_1h > 0` | Any rain in last hour |
| Snow | `snow_1h > 0` | Any snow in last hour |
| Heat | `temperature > 95` | Fahrenheit (°F) |
| Air Quality | `aqi_unhealthy` | Unhealthy AQI index (future) |

### Modifying Thresholds

To change alert thresholds, edit the `analyze_weather_alerts()` function in `weather_alerts_dag.py`:

```python
# For Slack Extreme Alerts:
if TEMPERATURE_UNIT.lower() == 'fahrenheit' and temp < 32:  # Cold threshold
if TEMPERATURE_UNIT.lower() == 'fahrenheit' and temp > 104:  # Heat threshold
if wind_speed > 50:  # Wind threshold

# For Hue Light Alerts:
if rain_1h and rain_1h > 0:  # Rain threshold
if snow_1h and snow_1h > 0:  # Snow threshold
if temp_fahrenheit and temp_fahrenheit > 95:  # Heat threshold
```

## Light Behavior

### Flash Behavior

- **Duration**: 15 seconds per alert
- **Automatic Return**: Lights automatically return to their previous state after the alert
- **Multiple Alerts**: If multiple conditions are active, lights flash sequentially:
  1. Rain (blue) - 15 seconds
  2. 2-second delay
  3. Wind (white) - 15 seconds
  4. 2-second delay
  5. Heat (red) - 15 seconds

## Troubleshooting

### Lights Not Flashing

1. **Check Configuration**
   - Verify `hue_bridge_ip` and `hue_api_key` are set correctly
   - Verify bridge is accessible: `ping 10.0.0.123`
   - Verify one of `hue_light_ids` or `hue_group_id` is configured

2. **Check Logs**
   ```bash
   # View DAG logs
   docker exec airflow-webserver airflow dags test hue_weather_alerts 2024-01-01

   # Or check logs in Airflow UI
   # DAGs → hue_weather_alerts → select a run → view logs
   ```

3. **Manual Test**
   - Trigger the DAG manually via Airflow UI
   - Check task logs for "Hue bridge not configured" warnings
   - Check for network errors connecting to the bridge

### API Key Invalid

1. Get your current API username from the bridge:
   ```bash
   curl -X GET https://10.0.0.123/api --insecure
   ```

2. If you don't have an API key:
   - Press the button on your Hue bridge
   - Send: `curl -X POST https://10.0.0.123/api --insecure -d '{"devicetype":"airflow_weather_alerts"}'`
   - This returns your new API key

3. Update the Airflow variable with the correct key

### Weather Data Not Available

1. Ensure the `fetch_weather_data` DAG is running successfully
2. Check that weather data is being stored in DuckDB:
   ```bash
   docker exec duckdb-container duckdb /data/airflow.duckdb "SELECT COUNT(*) FROM weather_observations"
   ```

### Network Requirements

The integration uses HTTP on port 80 for communication with the Hue bridge, so no SSL certificate verification is needed. Ensure your Hue bridge is accessible at `http://<bridge-ip>:80`.

## Testing

### Manual DAG Run

```bash
# Trigger the DAG for a specific date
docker exec airflow-webserver airflow dags test weather_alerts 2024-01-15

# Or use the Airflow UI:
# DAGs → weather_alerts → Trigger DAG
```

### Check Recent Runs

```bash
# List recent DAG runs
docker exec airflow-webserver airflow dags list-runs -d weather_alerts

# Get details of a specific run
docker exec airflow-webserver airflow dags list-runs -d weather_alerts | head -5
```

### View Task Logs

1. In Airflow UI: DAGs → weather_alerts → select run → click task
2. Or via CLI:
   ```bash
   # Check time window verification
   docker exec airflow-webserver airflow tasks log weather_alerts check_time_window 2024-01-15T09:00:00

   # Check 14-day query
   docker exec airflow-webserver airflow tasks log weather_alerts query_14day_weather 2024-01-15T09:00:00

   # Check alert analysis
   docker exec airflow-webserver airflow tasks log weather_alerts analyze_weather_alerts 2024-01-15T09:00:00

   # Check unified alert sending
   docker exec airflow-webserver airflow tasks log weather_alerts send_unified_alerts 2024-01-15T09:00:00
   ```

## Integration with Existing Weather Monitoring

This DAG consolidates alerting from the existing `fetch_weather_data` DAG:

- **fetch_weather_data** (runs every 4 hours): Fetches weather data from OpenWeather API, stores in DuckDB
- **weather_alerts** (runs 4 times daily): Analyzes last 14 days of data, sends unified alerts to Slack and Hue lights

### Separation of Concerns

- **fetch_weather_data**: Data collection and storage
- **weather_alerts**: Alert analysis and multi-channel notification

Both DAGs operate independently. If the Hue bridge is unavailable or not configured, Slack alerts will still be sent (and vice versa).

## Weather Data Visualizations

The DAG automatically generates **12 different charts** visualizing the past 14 days of weather data:

### Chart Libraries

- **matplotlib**: 4 static PNG charts (temperature timelines, daily ranges, etc.)
- **plotly**: 4 interactive HTML charts (dashboards, heatmaps, 3D plots)
- **seaborn**: 4 statistical charts (correlations, distributions, violin plots)

### Chart Examples

1. **Temperature Timeline**: Line chart showing temperature trends over 14 days
2. **Daily Temperature Range**: Bar chart with min/max error bars
3. **Humidity & Wind Speed**: Dual-axis comparison chart
4. **Weather Conditions Distribution**: Pie chart of condition types
5. **Multi-Metric Dashboard**: Interactive 3-panel time series (plotly)
6. **Temperature Heatmap**: Hour-by-day temperature grid (plotly)
7. **3D Scatter Plot**: Temperature vs Humidity vs Wind Speed (plotly)
8. **Temperature Box Plot**: Daily distribution statistics (plotly)
9. **Correlation Heatmap**: Metric relationships matrix
10. **Pair Plot**: Pairwise scatter plots with distributions
11. **Distribution Plots**: Histograms with KDE curves for each metric
12. **Violin Plot**: Temperature distribution by weather condition

### Accessing Charts

Charts are saved to `/tmp/weather_charts/` in the Airflow container:

```bash
# Copy charts from container to host
docker cp airflow-scheduler:/tmp/weather_charts ./weather_charts

# View interactive plotly charts in browser
open weather_charts/weather_dashboard.html
```

See [CHART_EXAMPLES.md](CHART_EXAMPLES.md) for detailed documentation on each chart type.

## Files

- `weather_alerts_dag.py`: Main DAG definition
- `../common/hue_notifications.py`: Philips Hue API integration module
- `../common/slack_notifications.py`: Slack notification integration module
- `../common/weather_visualizations.py`: Chart generation utilities
- `CHART_EXAMPLES.md`: Comprehensive chart documentation with examples
- `README.md`: This documentation

## Code Examples

### HueNotifier Class

```python
from common.hue_notifications import HueNotifier

# Initialize with Airflow Variables
hue = HueNotifier()

# Check if configured
if hue.is_configured():
    # Flash specific light
    hue.flash_light('1')

    # Flash group of lights
    hue.flash_light('group_1')

    # Flash for multiple weather conditions
    hue.flash_lights_for_weather(['rain', 'wind'])
```

## Future Enhancements

Possible improvements for future versions:

- Support for Hue Scene activation instead of flashing
- Color intensity based on alert severity
- Multiple color patterns for different alert combinations
- Integration with Hue Routines and automation
- Configurable flash duration and intensity
- Mobile app notifications alongside light alerts

## Support

For issues or questions:

1. Check the [Philips Hue API Documentation](https://developers.meethue.com/)
2. Review logs in Airflow UI
3. Verify bridge connectivity and API key
4. Check that weather data is being properly stored in DuckDB
