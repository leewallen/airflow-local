# Philips Hue Weather Alerts Architecture

## System Overview

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                         Weather Monitoring System                           │
│                                                                              │
│  ┌──────────────────┐         ┌──────────────────┐   ┌───────────────────┐ │
│  │   OpenWeather    │         │      DuckDB      │   │  Slack Webhooks   │ │
│  │      API         │────────▶│  Weather Data    │──▶│  (Text Alerts)    │ │
│  └──────────────────┘         │  Storage         │   └───────────────────┘ │
│         ▲                      └──────────────────┘                          │
│         │                              ▲                                    │
│    Every 4 hrs                         │                                    │
│         │                    ┌─────────┴─────────────────┐                  │
│  ┌──────┴──────────────────┐ │                           │                  │
│  │ fetch_weather_data DAG  │ │                           │                  │
│  │ (00:05, 04:05,...)      │ │                           │                  │
│  └─────────────────────────┘ │                           │                  │
│                               │                           │                  │
└───────────────────────────────┼───────────────────────────┼──────────────────┘
                                │                           │
                                │ Weather Data Available    │
                                │ (triggers after 5 mins)   │
                                │                           │
                         ┌──────▼───────────────────────────▼──────┐
                         │                                          │
                         │    hue_weather_alerts DAG               │
                         │    (00:05, 04:05,... + 5 min delay)    │
                         │                                          │
                         └──────────────────────────────────────────┘
                                        │
                   ┌────────────────────┼────────────────────┐
                   │                    │                    │
         ┌─────────▼──────────┐ ┌──────▼──────────┐ ┌──────▼──────────┐
         │ query_latest_      │ │ determine_      │ │ flash_hue_      │
         │ weather            │ │ alerts          │ │ lights          │
         │                    │ │                 │ │                 │
         │ • DuckDB query     │ │ • Rain (>0mm)   │ │ • Set color     │
         │ • Latest obs       │ │ • Snow (>0mm)   │ │ • Send alert    │
         │ • XCom push        │ │ • Heat (>95°F)  │ │ • Wait          │
         │                    │ │ • Air Quality   │ │ • Restore state │
         └────────────────────┘ └─────────────────┘ └─────────────────┘
                                                              │
                                          ┌───────────────────┤
                                          │                   │
                                    ┌─────▼───────────────────▼─────┐
                                    │  HTTP Proxy on Mac (Port 8889) │
                                    │  (Bridges Docker to Host Net)  │
                                    └─────────┬─────────────────────┘
                                              │
                                    ┌─────────▼──────────────┐
                                    │  Philips Hue Bridge    │
                                    │  10.0.0.129:80         │
                                    │                        │
                                    │ • Light 18 (Office)    │
                                    │ • Group 84 (Office)    │
                                    │ • Group 85 (Family)    │
                                    │ • Other groups/lights  │
                                    └────────────────────────┘
                                              │
                                    ┌─────────▼──────────────┐
                                    │  Smart Light Actions   │
                                    │                        │
                                    │ 1. Capture state       │
                                    │ 2. Set alert color     │
                                    │ 3. Send alert flash    │
                                    │ 4. Wait (7.5 sec)      │
                                    │ 5. Restore original    │
                                    └────────────────────────┘
```

## Data Flow Diagram

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                           Daily Weather Alert Flow                          │
└─────────────────────────────────────────────────────────────────────────────┘

TIME: 00:05 (every 4 hours)
│
├─▶ fetch_weather_data DAG starts
│   ├─ Fetch from OpenWeather API
│   ├─ Store in DuckDB
│   └─ Send Slack alerts (text-based)
│
│   [5-minute delay for data processing]
│
├─▶ hue_weather_alerts DAG starts (00:05 + 5 min = 00:10 actual)
│   │
│   ├─ query_latest_weather
│   │  └─ SELECT * FROM weather_observations ORDER BY observation_time DESC LIMIT 1
│   │     └─ XCom: weather_data
│   │
│   ├─ determine_alerts
│   │  ├─ rain_1h > 0           ────▶ Alert: 'rain' (Blue)
│   │  ├─ snow_1h > 0           ────▶ Alert: 'snow' (Purple)
│   │  ├─ temp_fahrenheit > 95  ────▶ Alert: 'heat' (Red)
│   │  └─ air_quality check     ────▶ Alert: 'air_quality' (Yellow) [future]
│   │     └─ XCom: alerts list
│   │
│   └─ flash_hue_lights
│      ├─ For each alert type (rain → snow → heat → air_quality)
│      │  ├─ For each target light
│      │  │  ├─ GET light state (save original)
│      │  │  ├─ PUT color payload (hue, sat=254, bri=254)
│      │  │  ├─ Wait 0.5s for color to apply
│      │  │  ├─ PUT alert signal (alert='lselect')
│      │  │  ├─ Wait 7.5s for alert to flash
│      │  │  └─ PUT restore original state
│      │  │
│      │  └─ Wait 2s between different alert types
│      │
│      └─ Log responses from Hue Bridge
│
└─▶ Complete (ready for next 4-hour interval)
```

## Component Architecture

### 1. **Airflow DAGs**

```
hue-weather-alerts/
├── hue_weather_alert_dag.py      ← Main orchestrator
├── README.md                      ← User documentation
└── __init__.py                    ← Package marker
```

### 2. **Python Modules**

```
common/
└── hue_notifications.py           ← HueNotifier class
    ├── get_light_state()          ← Fetch current light settings
    ├── set_light_state()          ← Restore light settings
    ├── flash_light()              ← Core alert logic
    └── flash_lights_for_weather() ← Orchestrate multi-light flashing
```

### 3. **External Services**

```
OpenWeather API
    │
    └─▶ fetch_weather_data DAG
        │
        └─▶ DuckDB (weather_observations table)
            │
            └─▶ hue_weather_alerts DAG
                │
                ├─▶ Slack (text alerts)
                │
                └─▶ Philips Hue Bridge
                    │
                    └─▶ Smart Lights (visual alerts)
```

### 4. **Configuration Chain**

```
Environment Variables (.env)
    ├─ HUE_BRIDGE_IP: host.docker.internal
    ├─ HUE_BRIDGE_PORT: 8889 (proxy port)
    ├─ HUE_API_KEY: u7KEUe... (authenticated)
    ├─ HUE_LIGHT_IDS: 18 (or empty for group mode)
    └─ HUE_GROUP_ID: 84 (Office group, if using groups)
        │
        └─▶ Airflow Variables (loaded by HueNotifier)
            │
            └─▶ HueNotifier initialization
```

## Network Architecture

```
┌──────────────────────────────────────┐
│        Docker Container Network      │
│                                      │
│  ┌────────────────────────────────┐  │
│  │  airflow-webserver             │  │
│  │  airflow-scheduler             │  │
│  │  airflow-worker                │  │
│  │                                │  │
│  │  ├─ Runs hue_weather_alerts    │  │
│  │  │  └─ HueNotifier calls       │  │
│  │  │     http://host.docker.     │  │
│  │  │         internal:8889       │  │
│  │  │         (HTTP proxy)        │  │
│  │  │                             │  │
│  │  └─ Queries DuckDB             │  │
│  │     PostgreSQL port 15432      │  │
│  │                                │  │
│  └────────────────────────────────┘  │
└──────────────────────────────────────┘
         │
         │ host.docker.internal:8889
         │ (routes to Mac localhost:8889)
         │
         ▼
┌──────────────────────────────────────┐
│         Mac (Host Machine)           │
│                                      │
│  ┌────────────────────────────────┐  │
│  │ HTTP Proxy Script              │  │
│  │ (localhost:8889)               │  │
│  │                                │  │
│  │ Forwards all traffic to:       │  │
│  │ http://10.0.0.129:80           │  │
│  │ (Real Hue Bridge)              │  │
│  │                                │  │
│  └────────────────────────────────┘  │
│         │                             │
└─────────┼─────────────────────────────┘
         │
         │ HTTP 10.0.0.129:80
         │ (Local network)
         │
         ▼
    ┌─────────────────┐
    │  Philips Hue    │
    │  Bridge         │
    │  10.0.0.129     │
    └─────────────────┘
```

## Alert Color Mapping

| Alert Type | Color | Hue Value | RGB Degrees | Trigger |
|---|---|---|---|---|
| **rain** | Blue | 43690 | 240° | rain_1h > 0 |
| **snow** | Purple | 54613 | 300° | snow_1h > 0 |
| **heat** | Red | 0 | 0°/360° | temp > 95°F |
| **air_quality** | Yellow | 10922 | 60° | AQI unhealthy |

## State Capture & Restore Flow

```
Light Initial State
    │
    ├─ hue: 8000 (warm white)
    ├─ sat: 50 (semi-saturated)
    ├─ bri: 100 (dimmed)
    └─ on: true
         │
         ▼
    Capture State (GET /lights/18)
         │
         ▼
    Set Alert Color (PUT with hue=43690, sat=254, bri=254)
    Light becomes: Bright Blue
         │
         ├─ Wait 0.5s for color to apply
         │
         ▼
    Send Alert Signal (PUT alert='lselect')
    Light flashes from bright blue
         │
         ├─ Wait 7.5s for alert to complete
         │
         ▼
    Restore Original State (PUT original_state)
    Light returns to: Warm white (hue=8000, sat=50, bri=100)
```

## Schedule & Timing

```
Time            Event                           Duration
────────────────────────────────────────────────────────────
00:00-00:05     fetch_weather_data DAG         ~5 minutes
                (fetch API, store DuckDB,
                 send Slack alerts)

00:05-00:10     [Delay for data processing]    5 minutes
                (allows weather data to be
                 fully stored before hue DAG)

00:10-00:20     hue_weather_alerts DAG         ~10 minutes
                (typical: 2 lights × 15s each
                 + state capture/restore +
                 inter-alert delays)

00:20+          Next 4-hour interval            Until 04:05
                (repeat cycle every 4 hours)
```

## Error Handling & Fallbacks

```
┌─────────────────────────────────────────────────────────────┐
│                  Error Handling Flow                        │
└─────────────────────────────────────────────────────────────┘

Bridge Not Configured
    └─▶ Log warning
    └─▶ Skip flashing
    └─▶ Continue with remaining tasks

State Capture Fails
    └─▶ Log error
    └─▶ Skip alert for that light
    └─▶ Continue with next light

API Key Invalid
    └─▶ Hue API returns 401 error
    └─▶ Log auth error
    └─▶ Mark as failed
    └─▶ Continue with next alert type

Network Timeout
    └─▶ RequestException caught
    └─▶ Log error details
    └─▶ Mark as failed
    └─▶ Continue execution

State Restore Fails
    └─▶ Log warning
    └─▶ Light may be stuck at alert color
    └─▶ Manual correction may be needed
```

## Integration Points

### With fetch_weather_data DAG
- Both run on same 4-hour schedule
- hue_weather_alerts depends on DuckDB having fresh data
- 5-minute delay ensures data consistency
- Can run independently if either is unavailable

### With Slack Alerts
- Both triggered by same weather conditions
- Slack sends text descriptions
- Hue provides visual physical alerts
- Complementary notification methods

### With Airflow Variables
- Configuration loaded at HueNotifier init
- Can be changed without DAG redeploy
- Airflow UI or CLI for management
- Fallback to environment variables

## System Dependencies

```
hue_weather_alerts DAG
    ├─ Airflow Core
    │  ├─ DAG class
    │  ├─ PythonOperator
    │  ├─ PostgresHook (for DuckDB)
    │  └─ Variable (for config)
    │
    ├─ Python Standard Library
    │  ├─ time (alert timing)
    │  ├─ json (API responses)
    │  ├─ logging (observability)
    │  └─ os (env vars)
    │
    ├─ External Dependencies
    │  └─ requests (HTTP to Hue Bridge)
    │
    └─ External Services
       ├─ DuckDB (weather data)
       ├─ Philips Hue Bridge (smart lights)
       └─ HTTP Proxy on Mac (network bridge)
```

See [HUE-ARCHITECTURE-DETAILED.md](../doctails/HUE-ARCHITECTURE.md) for implementation details.
