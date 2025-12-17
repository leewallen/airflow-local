#!/usr/bin/env python3
"""
Backup weather_observations data from DuckDB to JSON file.

This script queries all weather observation data from DuckDB and exports it
to a JSON file with a timestamp in the filename.

Requirements:
- Must be run inside Airflow Docker container (has access to Airflow packages)
- DuckDB connection must be configured in Airflow

Usage:
    # Run inside Docker container
    docker exec -it airflow-scheduler python3 /opt/airflow/backup_weather_data.py

    # Or copy script to container and run
    docker cp backup_weather_data.py airflow-scheduler:/opt/airflow/
    docker exec -it airflow-scheduler python3 /opt/airflow/backup_weather_data.py

    # Backup to specific file
    docker exec -it airflow-scheduler python3 /opt/airflow/backup_weather_data.py --output /tmp/backup.json

    # Backup only recent data (last N days)
    docker exec -it airflow-scheduler python3 /opt/airflow/backup_weather_data.py --days 30

    # Copy backup from container to host
    docker cp airflow-scheduler:/tmp/weather_observations_backup_*.json ./
"""

import argparse
import json
import os
import sys
from datetime import datetime, timedelta
from pathlib import Path

# Find project root (directory containing .git)
def find_project_root():
    current = Path(__file__).resolve().parent
    while current != current.parent:
        if (current / '.git').exists():
            return current
        current = current.parent
    raise RuntimeError("Could not find project root (no .git directory found)")

# Add dags directory to path for imports
project_root = find_project_root()
sys.path.insert(0, str(project_root / 'dags'))


def backup_weather_data(output_file: str = None, days: int = None) -> dict:
    """
    Backup weather_observations data to JSON file.

    Args:
        output_file: Path to output JSON file (default: timestamped file in current dir)
        days: Only backup last N days of data (default: all data)

    Returns:
        dict: Statistics about the backup (record_count, file_size, etc.)
    """
    from airflow.providers.postgres.hooks.postgres import PostgresHook

    # Generate default output filename if not provided
    if not output_file:
        timestamp = datetime.now().strftime('%Y%m%d_%H%M%S')
        output_file = f'weather_observations_backup_{timestamp}.json'

    print(f"📦 Starting weather data backup...")
    print(f"   Output file: {output_file}")

    # Build SQL query
    if days:
        print(f"   Filter: Last {days} days")
        cutoff_date = datetime.now() - timedelta(days=days)
        sql = f"""
        SELECT *
        FROM weather_observations
        WHERE observation_time >= '{cutoff_date.isoformat()}'
        ORDER BY observation_time DESC
        """
    else:
        print(f"   Filter: All records")
        sql = """
        SELECT *
        FROM weather_observations
        ORDER BY observation_time DESC
        """

    try:
        # Connect to DuckDB via PostgresHook
        hook = PostgresHook(postgres_conn_id='duckdb_default')
        print("   ✓ Connected to DuckDB")

        # Execute query
        print("   ⏳ Querying database...")
        conn = hook.get_conn()
        cursor = conn.cursor()
        cursor.execute(sql)

        # Get column names
        columns = [desc[0] for desc in cursor.description]

        # Fetch all rows
        rows = cursor.fetchall()
        record_count = len(rows)

        print(f"   ✓ Retrieved {record_count} records")

        # Convert rows to list of dictionaries
        records = []
        for row in rows:
            record = {}
            for i, col in enumerate(columns):
                value = row[i]
                # Convert datetime objects to ISO format strings
                if hasattr(value, 'isoformat'):
                    value = value.isoformat()
                record[col] = value
            records.append(record)

        # Create backup metadata
        backup_data = {
            'backup_metadata': {
                'created_at': datetime.now().isoformat(),
                'record_count': record_count,
                'filter': f'last_{days}_days' if days else 'all_records',
                'table': 'weather_observations',
                'version': '1.0'
            },
            'records': records
        }

        # Write to JSON file
        print(f"   ⏳ Writing to {output_file}...")
        output_path = Path(output_file)
        output_path.parent.mkdir(parents=True, exist_ok=True)

        with open(output_file, 'w') as f:
            json.dump(backup_data, f, indent=2, default=str)

        # Get file size
        file_size = output_path.stat().st_size
        file_size_mb = file_size / (1024 * 1024)

        # Close connection
        cursor.close()
        conn.close()

        print(f"")
        print(f"✅ Backup completed successfully!")
        print(f"")
        print(f"   Records backed up: {record_count}")
        print(f"   File size: {file_size_mb:.2f} MB")
        print(f"   Output file: {output_file}")

        return {
            'success': True,
            'record_count': record_count,
            'file_size': file_size,
            'output_file': output_file
        }

    except Exception as e:
        print(f"")
        print(f"❌ Error during backup: {str(e)}")
        print(f"")
        print(f"Troubleshooting:")
        print(f"1. Ensure Airflow is running: ./restart-airflow.sh")
        print(f"2. Check DuckDB connection in Airflow UI: Admin > Connections > duckdb_default")
        print(f"3. Verify weather_observations table exists")
        return {
            'success': False,
            'error': str(e)
        }


def main():
    """Parse arguments and run backup."""
    parser = argparse.ArgumentParser(
        description='Backup weather_observations data from DuckDB to JSON'
    )
    parser.add_argument(
        '--output', '-o',
        type=str,
        help='Output JSON file path (default: timestamped file in current directory)'
    )
    parser.add_argument(
        '--days', '-d',
        type=int,
        help='Only backup last N days of data (default: all data)'
    )

    args = parser.parse_args()

    # Run backup
    result = backup_weather_data(
        output_file=args.output,
        days=args.days
    )

    # Exit with appropriate code
    sys.exit(0 if result.get('success') else 1)


if __name__ == '__main__':
    main()
