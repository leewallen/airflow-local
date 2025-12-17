# SMS Alerts - Quick Start

## 2-Minute Setup

### Step 1: Set SMS Recipients

```bash
airflow variables set weather_sms_recipients '[
  {"phone": "2025551234", "provider": "verizon"},
  {"phone": "5551234567", "provider": "tmobile"}
]'
```

### Step 2: Set Preferences (Optional)

```bash
# Temperature: 'fahrenheit' or 'celsius'
airflow variables set weather_temperature_unit "fahrenheit"

# Wind speed: 'mph' or 'kph'
airflow variables set weather_wind_speed_unit "mph"
```

### Step 3: Trigger DAG

Go to Airflow UI → `fetch_weather_data` → Trigger DAG

You should receive SMS alerts and broadcast stats!

---

## Carrier Reference

| Carrier | Provider Name |
|---------|---------------|
| Verizon | `verizon` |
| T-Mobile | `tmobile` |
| AT&T | `at&t` |
| Sprint | `sprint` |
| US Cellular | `uscc` |

---

## Alert Conditions

**Cold Alert** (< 32°F or < 0°C)
**Heat Alert** (> 104°F or > 40°C)
**Wind Alert** (> 50 mph or kph)

---

## Troubleshooting

### SMS not received
1. Check phone number format: `2025551234` (no dashes)
2. Check carrier matches provider name
3. Verify rate limits (max 3 SMS/minute per number)

### View logs
```bash
# In Airflow UI:
DAG Run → send_alert_sms (or broadcast_weather_stats) → Logs
```

---

## Key Features

✅ **No Gmail needed** - Uses Airflow's built-in email
✅ **Free** - No external services required
✅ **Temperature units** - Fahrenheit or Celsius
✅ **Wind speed units** - MPH or KPH
✅ **Multiple carriers** - Verizon, T-Mobile, AT&T, Sprint, US Cellular

---

See [SMS Alerts Configuration Guide](sms-alerts-setup.md) for detailed instructions.
