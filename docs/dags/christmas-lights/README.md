# Christmas Lights DAG

Airflow DAGs for automatically controlling Christmas lights (Garage Overhead Lights) via Philips Hue.

## Overview

This module contains two DAGs that work together to automate your Christmas lights:

1. **`christmas_lights_turn_on`** - Turns lights ON at 4:00 PM Pacific daily
2. **`christmas_lights_turn_off`** - Turns lights OFF at 11:00 PM Pacific daily

## Hardware Configuration

- **Hue Group**: 91 (Garage Overhead Lights)
- **Hue Light**: 3 (single light in group)
- **Light Color**: Warm white (color temperature: 366 mired / ~2732K)
- **Brightness**: Maximum (254)

## Schedule

| DAG | Time (Pacific) | Cron Schedule | Description |
|-----|---------------|---------------|-------------|
| `christmas_lights_turn_on` | 4:00 PM | `0 16 * * *` | Turns lights on every evening |
| `christmas_lights_turn_off` | 11:00 PM | `0 23 * * *` | Turns lights off every night |

## Requirements

### Airflow Variables

The following Airflow variables must be configured:

- **`hue_bridge_ip`**: IP address of your Philips Hue bridge
- **`hue_api_key`**: API key/username for Hue bridge authentication
- **`hue_bridge_port`**: (Optional) Port for Hue bridge (default: 80)

### Configuration

Set the required variables:

```bash
# Set via docker exec
docker exec airflow-webserver airflow variables set hue_bridge_ip "10.0.0.129"
docker exec airflow-webserver airflow variables set hue_api_key "your-api-key-here"
```

Or set via environment variables in `.env`:

```bash
HUE_BRIDGE_IP=10.0.0.129
HUE_API_KEY=your-api-key-here
HUE_BRIDGE_PORT=80
```

## Usage

### Manual Testing

Test turning lights on:
```bash
docker exec airflow-scheduler airflow dags test christmas_lights_turn_on $(date +%Y-%m-%d)
```

Test turning lights off:
```bash
docker exec airflow-scheduler airflow dags test christmas_lights_turn_off $(date +%Y-%m-%d)
```

### Trigger Manually via CLI

```bash
# Turn on now
docker exec airflow-scheduler airflow dags trigger christmas_lights_turn_on

# Turn off now
docker exec airflow-scheduler airflow dags trigger christmas_lights_turn_off
```

### Check DAG Status

```bash
docker exec airflow-scheduler airflow dags list | grep christmas
```

## Customization

### Adjust Times

To change when lights turn on/off, edit the `schedule_interval` in [christmas_lights_dag.py](christmas_lights_dag.py):

```python
# Current: Turn on at 4 PM
schedule_interval='0 16 * * *'

# Example: Turn on at 4:30 PM
schedule_interval='30 16 * * *'

# Example: Turn on at sunset (varies by season - requires additional logic)
```

### Adjust Light Color/Brightness

Modify the `state` dictionary in `turn_on_christmas_lights()`:

```python
state = {
    'on': True,
    'bri': 254,      # Brightness (1-254)
    'ct': 366,       # Color temperature (warm white)
}

# Or use RGB color with hue/saturation:
state = {
    'on': True,
    'bri': 254,
    'hue': 0,        # Red hue
    'sat': 254,      # Full saturation
}
```

## Architecture

The DAG uses the `HueNotifier` class from [hue_notifications.py](../common/hue_notifications.py) which:

1. Connects to Philips Hue Bridge via HTTP API
2. Uses the `/groups/{id}/action` endpoint for group control
3. Sends commands to turn lights on/off with specified colors

## Troubleshooting

### Lights Not Responding

1. Check Hue bridge is reachable:
   ```bash
   curl http://10.0.0.129/api/your-api-key/groups/91
   ```

2. Verify Airflow variables are set:
   ```bash
   docker exec airflow-scheduler airflow variables get hue_bridge_ip
   docker exec airflow-scheduler airflow variables get hue_api_key
   ```

3. Check DAG logs:
   ```bash
   docker exec airflow-scheduler airflow dags test christmas_lights_turn_on $(date +%Y-%m-%d)
   ```

### Wrong Group/Light

If you need to use a different group or light:

1. List available groups:
   ```bash
   curl http://10.0.0.129/api/your-api-key/groups | python3 -m json.tool
   ```

2. Update `CHRISTMAS_LIGHTS_GROUP_ID` in [christmas_lights_dag.py](christmas_lights_dag.py)

## Tags

- `christmas` - Christmas-related automation
- `hue` - Philips Hue integration
- `lights` - Light control
