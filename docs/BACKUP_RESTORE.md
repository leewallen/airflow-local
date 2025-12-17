# Weather Data Backup and Restore

This guide explains how to backup and restore weather_observations data from DuckDB.

## Overview

Four files are provided for managing weather data:

- **[backup.sh](backup.sh)** - Shell wrapper to run backup (easiest to use)
- **[restore.sh](restore.sh)** - Shell wrapper to run restore (easiest to use)
- **[backup_weather_data.py](backup_weather_data.py)** - Python script that runs inside Docker
- **[restore_weather_data.py](restore_weather_data.py)** - Python script that runs inside Docker

## Requirements

- Airflow must be running (`./restart-airflow.sh`)
- DuckDB connection must be configured (connection ID: `duckdb_default`)
- Docker must be running with airflow-scheduler container

## Backup Weather Data

### Easy Method: Using backup.sh

```bash
# Backup all data to timestamped file
./backup.sh

# Backup only recent data (last 30 days)
./backup.sh --days 30

# Backup to specific filename
./backup.sh --output my_backup.json

# Backup last 7 days to specific file
./backup.sh --days 7 --output weekly_backup.json
```

The backup.sh script automatically:
1. Checks if Airflow is running
2. Copies the Python script to the container
3. Runs the backup inside the container
4. Copies the backup file back to your host machine
5. Shows the backup file location

### Advanced Method: Running Python Script Directly in Docker

```bash
# Copy Python script to container
docker cp backup_weather_data.py airflow-scheduler:/opt/airflow/

# Backup all data
docker exec -it airflow-scheduler python3 /opt/airflow/backup_weather_data.py

# Backup only recent data (last 30 days)
docker exec -it airflow-scheduler python3 /opt/airflow/backup_weather_data.py --days 30

# Backup to specific file inside container
docker exec -it airflow-scheduler python3 /opt/airflow/backup_weather_data.py --output /tmp/backup.json

# Copy backup from container to host
docker cp airflow-scheduler:/tmp/weather_observations_backup_*.json ./
```

### Backup Output

The backup script creates a JSON file with the following structure:

```json
{
  "backup_metadata": {
    "created_at": "2023-12-15T14:30:22.123456",
    "record_count": 1440,
    "filter": "all_records",
    "table": "weather_observations",
    "version": "1.0"
  },
  "records": [
    {
      "observation_time": "2023-12-15T14:00:00+00:00",
      "latitude": 47.7827,
      "longitude": -122.1999,
      "city_name": "Bothell",
      "temp": 283.15,
      "humidity": 75,
      ...
    }
  ]
}
```

## Restore Weather Data

### Easy Method: Using restore.sh

```bash
# Restore from backup file (with confirmation prompt)
./restore.sh --input weather_observations_backup_20231215_143022.json

# Restore without confirmation prompt (dangerous!)
./restore.sh --input backup.json --force

# Append data instead of truncating table first
./restore.sh --input backup.json --append

# Append without confirmation
./restore.sh --input backup.json --append --force
```

The restore.sh script automatically:
1. Checks if Airflow is running
2. Copies the backup file to the container
3. Copies the Python restore script to the container
4. Runs the restore inside the container
5. Shows the restore progress

The script will prompt for confirmation before truncating existing data:

```
⚠️  WARNING: This operation will modify the weather_observations table!

   Action: TRUNCATE existing data, then INSERT 1440 records
   Impact: ALL EXISTING DATA WILL BE DELETED

Do you want to continue? (yes/no):
```

### Advanced Method: Running Python Script Directly in Docker

```bash
# Copy scripts and backup to container
docker cp restore_weather_data.py airflow-scheduler:/opt/airflow/
docker cp backup.json airflow-scheduler:/tmp/

# Restore with confirmation prompt
docker exec -it airflow-scheduler python3 /opt/airflow/restore_weather_data.py --input /tmp/backup.json

# Restore without confirmation
docker exec -it airflow-scheduler python3 /opt/airflow/restore_weather_data.py --input /tmp/backup.json --force

# Append data instead of truncating
docker exec -it airflow-scheduler python3 /opt/airflow/restore_weather_data.py --input /tmp/backup.json --append
```

### Restore Modes

| Mode | Flag | Behavior | Use Case |
|------|------|----------|----------|
| **Truncate** | (default) | Deletes all existing data, then inserts backup | Full restore, replace corrupted data |
| **Append** | `--append` | Inserts backup data without deleting existing | Merge backups, add historical data |
| **Force** | `--force` | Skips confirmation prompt | Automation, scripts |

### Restore Output

```bash
📥 Starting weather data restore...
   Input file: weather_observations_backup_20231215_143022.json
   ⏳ Reading backup file...
   ✓ Loaded backup file

   Backup metadata:
     Created: 2023-12-15T14:30:22.123456
     Records: 1440
     Filter: all_records
     Version: 1.0

   ⏳ Connecting to DuckDB...
   ✓ Connected to DuckDB
   ⏳ Truncating existing data...
   ✓ Existing data removed
   ⏳ Inserting 1440 records...
   ⏳ Progress: 100/1440 (6.9%) - Batch 1/15
   ⏳ Progress: 200/1440 (13.9%) - Batch 2/15
   ...
   ⏳ Progress: 1440/1440 (100.0%) - Batch 15/15

✅ Restore completed successfully!

   Records inserted: 1440
```

## Common Use Cases

### 1. Daily Backup

Create a daily backup before maintenance:

```bash
mkdir -p backups
./backup.sh --output backups/daily_$(date +%Y%m%d).json
```

### 2. Weekly Full Backup

Backup all data weekly:

```bash
mkdir -p backups/weekly
./backup.sh --output backups/weekly/full_$(date +%Y%m%d).json
```

### 3. Archive Old Data

Backup and remove data older than 90 days:

```bash
# Backup all data first
./backup.sh --output backups/archive_before_cleanup.json

# Then manually delete old data in Airflow SQL:
# DELETE FROM weather_observations WHERE observation_time < NOW() - INTERVAL '90 days';
```

### 4. Migrate Between Environments

```bash
# On source environment
./backup.sh --output migration.json

# Copy migration.json to target environment

# On target environment
./restore.sh --input migration.json
```

### 5. Disaster Recovery

```bash
# Restore from most recent backup
./restore.sh --input backups/latest.json --force
```

### 6. Merge Historical Data

```bash
# Append old backup without removing current data
./restore.sh --input historical_data.json --append
```

## Automation

### Cron Job for Daily Backups

Add to crontab:

```bash
# Daily backup at 2 AM
0 2 * * * cd /path/to/airflow-local && ./backup.sh --output backups/daily_$(date +\%Y\%m\%d).json
```

### Backup Retention Script

Create `cleanup_old_backups.sh`:

```bash
#!/bin/bash
# Keep only last 30 days of backups
find backups/ -name "*.json" -mtime +30 -delete
```

## Troubleshooting

### Error: "SLACK_BOT_TOKEN environment variable not set"

This is a warning that can be ignored if you're not using Slack file uploads. The backup/restore scripts don't use Slack.

### Error: "duckdb_default connection not found"

**Solution**: Ensure Airflow is running and DuckDB connection is configured:

```bash
# Restart Airflow
./restart-airflow.sh

# Check connection in Airflow UI
# Go to: Admin > Connections > duckdb_default
```

### Error: "File not found"

**Solution**: Provide the full path to the backup file:

```bash
python3 restore_weather_data.py --input /full/path/to/backup.json
```

### Error: "weather_observations table does not exist"

**Solution**: Run the weather DAG at least once to create the table:

1. Open Airflow UI: http://localhost:8080
2. Enable `fetch_weather_data` DAG
3. Trigger the DAG manually
4. Wait for it to complete
5. Try backup/restore again

### Restore Takes Too Long

**Solution**: The restore script inserts in batches of 100 records. For large datasets, you can modify the `batch_size` variable in [restore_weather_data.py](restore_weather_data.py):

```python
batch_size = 500  # Increase from 100 to 500
```

### Partial Restore Failure

If some batches fail during restore, the script will continue and report:

```
⚠️  Restore completed with errors

   Records inserted: 1200
   Records failed: 240
```

Check the Airflow logs for SQL errors or constraint violations.

## Backup File Format

### Metadata

| Field | Type | Description |
|-------|------|-------------|
| `created_at` | ISO datetime | When backup was created |
| `record_count` | Integer | Number of records in backup |
| `filter` | String | Filter used (`all_records` or `last_N_days`) |
| `table` | String | Source table name (`weather_observations`) |
| `version` | String | Backup format version |

### Records

Each record contains all columns from the `weather_observations` table:

- **Timestamps**: `observation_time`, `sunrise`, `sunset`
- **Location**: `latitude`, `longitude`, `city_id`, `city_name`, `country_code`
- **Weather**: `weather_id`, `weather_main`, `weather_description`, `weather_icon`
- **Temperature**: `temp`, `feels_like`, `temp_min`, `temp_max` (in Kelvin)
- **Atmospheric**: `pressure`, `humidity`, `sea_level`, `grnd_level`, `cloudiness`
- **Wind**: `wind_speed`, `wind_deg`, `wind_gust`
- **Precipitation**: `rain_1h`, `snow_1h`
- **Other**: `visibility`, `timezone_offset`

## Security Best Practices

1. **Backup Storage**
   - Store backups in a secure location
   - Encrypt sensitive backups
   - Use `.gitignore` to exclude backup files from git

2. **Access Control**
   - Restrict access to backup files (may contain location data)
   - Use appropriate file permissions: `chmod 600 backup.json`

3. **Validation**
   - Always test restore on a non-production environment first
   - Verify record counts after restore
   - Check data integrity (no NULL values in required fields)

## See Also

- [weather_dag.py](dags/fetch-weather-data/weather_dag.py) - Weather data collection DAG
- [weather_alerts_dag.py](dags/weather-alerts/weather_alerts_dag.py) - Weather alerting DAG
- [restart-airflow.sh](restart-airflow.sh) - Airflow deployment script
