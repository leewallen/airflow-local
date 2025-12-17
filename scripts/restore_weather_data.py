#!/usr/bin/env python3
"""
Restore weather_observations data from JSON backup to DuckDB.

This script reads a JSON backup file and restores the data to the
weather_observations table in DuckDB.

Requirements:
- Must be run inside Airflow Docker container (has access to Airflow packages)
- DuckDB connection must be configured in Airflow
- Backup JSON file created by backup_weather_data.py

Usage:
    # Copy backup to container
    docker cp backup.json airflow-scheduler:/tmp/

    # Run restore inside container (with confirmation prompt)
    docker exec -it airflow-scheduler python3 /opt/airflow/restore_weather_data.py --input /tmp/backup.json

    # Restore without confirmation prompt (dangerous!)
    docker exec -it airflow-scheduler python3 /opt/airflow/restore_weather_data.py --input /tmp/backup.json --force

    # Append data instead of truncating table first
    docker exec -it airflow-scheduler python3 /opt/airflow/restore_weather_data.py --input /tmp/backup.json --append
"""

import argparse
import json
import os
import sys
from datetime import datetime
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


def confirm_restore(record_count: int, truncate: bool) -> bool:
    """
    Ask user to confirm restoration.

    Args:
        record_count: Number of records to restore
        truncate: Whether existing data will be truncated

    Returns:
        bool: True if user confirms, False otherwise
    """
    print("")
    print("⚠️  WARNING: This operation will modify the weather_observations table!")
    print("")
    if truncate:
        print(f"   Action: TRUNCATE existing data, then INSERT {record_count} records")
        print(f"   Impact: ALL EXISTING DATA WILL BE DELETED")
    else:
        print(f"   Action: INSERT {record_count} records (append mode)")
        print(f"   Impact: Records will be added to existing data")
    print("")

    response = input("Do you want to continue? (yes/no): ").strip().lower()
    return response in ['yes', 'y']


def restore_weather_data(input_file: str, force: bool = False, append: bool = False) -> dict:
    """
    Restore weather_observations data from JSON backup.

    Args:
        input_file: Path to input JSON backup file
        force: Skip confirmation prompt
        append: Append data instead of truncating first

    Returns:
        dict: Statistics about the restore (record_count, success, etc.)
    """
    from airflow.providers.postgres.hooks.postgres import PostgresHook

    print(f"📥 Starting weather data restore...")
    print(f"   Input file: {input_file}")

    # Validate input file exists
    input_path = Path(input_file)
    if not input_path.exists():
        print(f"")
        print(f"❌ Error: Input file not found: {input_file}")
        return {
            'success': False,
            'error': 'File not found'
        }

    try:
        # Read JSON backup file
        print("   ⏳ Reading backup file...")
        with open(input_file, 'r') as f:
            backup_data = json.load(f)

        # Validate backup structure
        if 'backup_metadata' not in backup_data or 'records' not in backup_data:
            print(f"")
            print(f"❌ Error: Invalid backup file format")
            print(f"   Expected keys: backup_metadata, records")
            return {
                'success': False,
                'error': 'Invalid backup format'
            }

        metadata = backup_data['backup_metadata']
        records = backup_data['records']
        record_count = len(records)

        print(f"   ✓ Loaded backup file")
        print(f"")
        print(f"   Backup metadata:")
        print(f"     Created: {metadata.get('created_at', 'Unknown')}")
        print(f"     Records: {metadata.get('record_count', record_count)}")
        print(f"     Filter: {metadata.get('filter', 'Unknown')}")
        print(f"     Version: {metadata.get('version', 'Unknown')}")

        if record_count == 0:
            print(f"")
            print(f"⚠️  Warning: Backup file contains 0 records, nothing to restore")
            return {
                'success': True,
                'record_count': 0,
                'message': 'No records to restore'
            }

        # Confirm restoration
        truncate = not append
        if not force:
            if not confirm_restore(record_count, truncate):
                print("")
                print("❌ Restore cancelled by user")
                return {
                    'success': False,
                    'error': 'Cancelled by user'
                }

        # Connect to DuckDB
        print("")
        print("   ⏳ Connecting to DuckDB...")
        hook = PostgresHook(postgres_conn_id='duckdb_default')
        conn = hook.get_conn()
        cursor = conn.cursor()
        print("   ✓ Connected to DuckDB")

        # Truncate table if not in append mode
        if truncate:
            print("   ⏳ Truncating existing data...")
            cursor.execute("DELETE FROM weather_observations")
            conn.commit()
            print("   ✓ Existing data removed")

        # Define column order (must match table schema)
        columns = [
            'observation_time', 'latitude', 'longitude', 'city_id', 'city_name',
            'country_code', 'timezone_offset', 'weather_id', 'weather_main',
            'weather_description', 'weather_icon', 'temp', 'feels_like',
            'temp_min', 'temp_max', 'pressure', 'humidity', 'sea_level',
            'grnd_level', 'wind_speed', 'wind_deg', 'wind_gust', 'visibility',
            'cloudiness', 'rain_1h', 'snow_1h', 'sunrise', 'sunset'
        ]

        # Insert records in batches
        print(f"   ⏳ Inserting {record_count} records...")
        batch_size = 100
        inserted_count = 0
        failed_count = 0

        for i in range(0, record_count, batch_size):
            batch = records[i:i + batch_size]
            batch_num = i // batch_size + 1
            total_batches = (record_count + batch_size - 1) // batch_size

            try:
                # Build multi-row insert statement
                values_list = []
                for record in batch:
                    values = []
                    for col in columns:
                        val = record.get(col)
                        if val is None:
                            values.append('NULL')
                        elif isinstance(val, str):
                            # Escape single quotes
                            escaped = val.replace("'", "''")
                            values.append(f"'{escaped}'")
                        elif isinstance(val, (int, float)):
                            values.append(str(val))
                        else:
                            values.append(f"'{val}'")
                    values_list.append(f"({', '.join(values)})")

                sql = f"""
                INSERT INTO weather_observations (
                    {', '.join(columns)}
                ) VALUES
                    {', '.join(values_list)}
                """

                cursor.execute(sql)
                conn.commit()
                inserted_count += len(batch)

                # Progress indicator
                progress = (inserted_count / record_count) * 100
                print(f"   ⏳ Progress: {inserted_count}/{record_count} ({progress:.1f}%) - Batch {batch_num}/{total_batches}")

            except Exception as e:
                failed_count += len(batch)
                print(f"   ⚠️  Warning: Failed to insert batch {batch_num}: {str(e)}")
                continue

        # Close connection
        cursor.close()
        conn.close()

        print(f"")
        if failed_count > 0:
            print(f"⚠️  Restore completed with errors")
            print(f"")
            print(f"   Records inserted: {inserted_count}")
            print(f"   Records failed: {failed_count}")
        else:
            print(f"✅ Restore completed successfully!")
            print(f"")
            print(f"   Records inserted: {inserted_count}")

        return {
            'success': True,
            'record_count': inserted_count,
            'failed_count': failed_count,
            'truncated': truncate
        }

    except Exception as e:
        print(f"")
        print(f"❌ Error during restore: {str(e)}")
        print(f"")
        print(f"Troubleshooting:")
        print(f"1. Ensure Airflow is running: ./restart-airflow.sh")
        print(f"2. Check DuckDB connection in Airflow UI: Admin > Connections > duckdb_default")
        print(f"3. Verify backup file is valid JSON")
        print(f"4. Check that weather_observations table exists")
        return {
            'success': False,
            'error': str(e)
        }


def main():
    """Parse arguments and run restore."""
    parser = argparse.ArgumentParser(
        description='Restore weather_observations data from JSON backup to DuckDB'
    )
    parser.add_argument(
        '--input', '-i',
        type=str,
        required=True,
        help='Input JSON backup file path'
    )
    parser.add_argument(
        '--force', '-f',
        action='store_true',
        help='Skip confirmation prompt (dangerous!)'
    )
    parser.add_argument(
        '--append', '-a',
        action='store_true',
        help='Append data instead of truncating table first'
    )

    args = parser.parse_args()

    # Run restore
    result = restore_weather_data(
        input_file=args.input,
        force=args.force,
        append=args.append
    )

    # Exit with appropriate code
    sys.exit(0 if result.get('success') else 1)


if __name__ == '__main__':
    main()
