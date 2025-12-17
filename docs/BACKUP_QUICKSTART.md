# Weather Data Backup - Quick Start

Simple guide for backing up and restoring weather data.

## Prerequisites

```bash
# Ensure Airflow is running
./restart-airflow.sh
```

## Backup Data

```bash
# Backup all weather data (creates timestamped file)
./backup.sh
```

**Output**: Creates file like `weather_observations_backup_20231215_143022.json`

### Other Backup Options

```bash
# Backup last 30 days only
./backup.sh --days 30

# Backup with custom filename
./backup.sh --output my_backup.json
```

## Restore Data

```bash
# Restore from backup (will ask for confirmation)
./restore.sh --input weather_observations_backup_20231215_143022.json
```

**Important**: This will DELETE all existing weather data and replace it with the backup.

### Other Restore Options

```bash
# Restore without asking for confirmation (dangerous!)
./restore.sh --input backup.json --force

# Add backup data to existing data (don't delete)
./restore.sh --input backup.json --append
```

## Common Tasks

### Before Making Database Changes

```bash
# Create safety backup
./backup.sh --output safety_backup.json
```

### Weekly Backups

```bash
# Create organized weekly backup
mkdir -p backups
./backup.sh --output backups/weekly_$(date +%Y%m%d).json
```

### Copy Backup to Another Machine

```bash
# On source machine
./backup.sh --output weather_data.json
scp weather_data.json user@target:/path/to/airflow-local/

# On target machine
./restore.sh --input weather_data.json
```

## Troubleshooting

### "airflow-scheduler container is not running"

**Solution**: Start Airflow first
```bash
./restart-airflow.sh
```

### "duckdb_default connection not found"

**Solution**: Airflow needs to be fully initialized
```bash
# Wait 60 seconds after starting Airflow
# Then try backup again
./backup.sh
```

### Can't find backup file

**Solution**: List all backup files
```bash
ls -lh weather_observations_backup_*.json
```

## Need More Help?

See [BACKUP_RESTORE.md](BACKUP_RESTORE.md) for detailed documentation.
