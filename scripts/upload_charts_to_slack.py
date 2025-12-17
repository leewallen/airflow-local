#!/usr/bin/env python3
"""
Upload weather chart HTML files to Slack.

This script uploads the weather_dashboard.html and weather_heatmap.html files
to Slack using the Slack Web API.

Requirements:
- SLACK_BOT_TOKEN environment variable must be set
- SLACK_CHANNEL_ID environment variable should be set (optional, defaults to general)

Usage:
    export SLACK_BOT_TOKEN="xoxb-your-bot-token"
    export SLACK_CHANNEL_ID="C1234567890"  # Optional
    python3 upload_charts_to_slack.py
"""

import os
import sys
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

from common.slack_notifications import SlackNotifier


def main():
    """Upload weather charts to Slack."""

    # Get Slack configuration from environment
    bot_token = os.getenv('SLACK_BOT_TOKEN')
    channel_id = os.getenv('SLACK_CHANNEL_ID')

    if not bot_token:
        print("❌ Error: SLACK_BOT_TOKEN environment variable not set")
        print("\nTo get a Slack bot token:")
        print("1. Go to https://api.slack.com/apps")
        print("2. Create a new app or select an existing one")
        print("3. Go to 'OAuth & Permissions'")
        print("4. Add the 'files:write' scope")
        print("5. Install the app to your workspace")
        print("6. Copy the 'Bot User OAuth Token' (starts with xoxb-)")
        print("\nThen run:")
        print('  export SLACK_BOT_TOKEN="xoxb-your-token-here"')
        return 1

    if not channel_id:
        print("⚠️  Warning: SLACK_CHANNEL_ID not set, files will be uploaded to your DMs")
        print("To upload to a specific channel:")
        print('  export SLACK_CHANNEL_ID="C1234567890"')
        print()

    # Chart files to upload (from /tmp/weather_charts)
    chart_dir = '/tmp/weather_charts'
    chart_files = [
        os.path.join(chart_dir, 'weather_dashboard.html'),
        os.path.join(chart_dir, 'weather_heatmap.html'),
    ]

    # Check if files exist
    missing_files = [f for f in chart_files if not os.path.exists(f)]
    if missing_files:
        print(f"❌ Error: Chart files not found:")
        for f in missing_files:
            print(f"  - {f}")
        print("\nMake sure to run the weather_alerts DAG first to generate the charts.")
        print("Or copy charts from the Airflow container:")
        print("  docker cp airflow-scheduler:/tmp/weather_charts /tmp/")
        return 1

    # Initialize Slack notifier
    notifier = SlackNotifier(bot_token=bot_token)

    if not notifier.is_file_upload_configured():
        print("❌ Error: Slack bot token not properly configured")
        return 1

    print("📤 Uploading weather charts to Slack...")
    print()

    # Upload charts
    results = notifier.upload_weather_charts(
        chart_files=chart_files,
        channels=channel_id,
        location="Seattle Weather"
    )

    # Print results
    success_count = sum(1 for success in results.values() if success)
    total_count = len(results)

    print()
    print(f"✅ Uploaded {success_count}/{total_count} files successfully")
    print()

    for file_path, success in results.items():
        filename = os.path.basename(file_path)
        status = "✅" if success else "❌"
        print(f"  {status} {filename}")

    return 0 if success_count == total_count else 1


if __name__ == '__main__':
    sys.exit(main())
