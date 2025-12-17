# Slack File Upload for Weather Charts

This guide explains how to upload weather visualization charts (HTML and PNG files) to Slack using the Slack Web API.

## Overview

The weather_alerts DAG generates 12 different charts visualizing weather data. You can automatically upload these charts to Slack channels for easy sharing and collaboration.

## Important: Webhook vs Bot Token

**Slack Incoming Webhooks** (used for text messages) **cannot upload files**. To upload files, you need:

1. **Slack Bot Token** (starts with `xoxb-`) - Required for file uploads via Slack Web API
2. **Channel ID** (e.g., `C1234567890`) - Where to upload the files

## Setup: Creating a Slack Bot Token

### Step 1: Create a Slack App

1. Go to [https://api.slack.com/apps](https://api.slack.com/apps)
2. Click **"Create New App"**
3. Choose **"From scratch"**
4. Enter:
   - **App Name**: `Weather Alerts Bot` (or any name you prefer)
   - **Workspace**: Select your Slack workspace
5. Click **"Create App"**

### Step 2: Add Required Permissions

1. In your app settings, go to **"OAuth & Permissions"** in the left sidebar
2. Scroll down to **"Scopes"** section
3. Under **"Bot Token Scopes"**, click **"Add an OAuth Scope"**
4. Add these scopes:
   - `files:write` - Upload files to Slack
   - `chat:write` - (Optional) Post messages as the bot
5. Scroll to the top and click **"Install to Workspace"**
6. Review the permissions and click **"Allow"**

### Step 3: Get Your Bot Token

1. After installation, you'll see **"Bot User OAuth Token"**
2. Copy this token (starts with `xoxb-`)
3. **Keep this token secret!** Never commit it to git

### Step 4: Get Channel ID

To upload files to a specific channel:

1. Open Slack in your browser
2. Navigate to the desired channel
3. The URL will look like: `https://your-workspace.slack.com/archives/C1234567890`
4. The Channel ID is the part after `/archives/` (e.g., `C1234567890`)

Alternatively, right-click the channel → **View channel details** → Bottom of the modal shows the Channel ID.

## Configuration

### Option 1: Environment Variables (Recommended)

Set these environment variables in your shell or in the Airflow container:

```bash
export SLACK_BOT_TOKEN="xoxb-your-bot-token-here"
export SLACK_CHANNEL_ID="C1234567890"  # Optional, defaults to DMs if not set
```

### Option 2: OpenTofu Configuration

Add to your `terraform.tfvars`:

```hcl
slack_bot_token = "xoxb-your-bot-token-here"
slack_channel_id = "C1234567890"
```

Then update the OpenTofu modules to set these as Airflow Variables.

## Usage

### Method 1: Standalone Script (Quick Upload)

Use the provided script to upload charts from `/tmp/weather_charts/`:

```bash
# Set environment variables
export SLACK_BOT_TOKEN="xoxb-your-bot-token"
export SLACK_CHANNEL_ID="C1234567890"

# Run the upload script
python3 upload_charts_to_slack.py
```

This uploads:
- `weather_dashboard.html`
- `weather_heatmap.html`

### Method 2: From Python Code

```python
from common.slack_notifications import SlackNotifier

# Initialize with bot token
notifier = SlackNotifier(bot_token="xoxb-your-token")

# Upload a single file
notifier.upload_file(
    file_path="/tmp/weather_charts/weather_dashboard.html",
    channels="C1234567890",
    title="Seattle Weather - Dashboard",
    initial_comment="📊 Weather visualization: Dashboard"
)

# Upload multiple weather charts
chart_files = [
    "/tmp/weather_charts/weather_dashboard.html",
    "/tmp/weather_charts/weather_heatmap.html"
]

results = notifier.upload_weather_charts(
    chart_files=chart_files,
    channels="C1234567890",
    location="Seattle Weather"
)
```

### Method 3: Add to Weather Alerts DAG

Integrate file upload into the weather_alerts DAG:

```python
def upload_charts_to_slack(**context):
    """Upload generated charts to Slack."""
    from common.slack_notifications import SlackNotifier
    from airflow.models import Variable
    import os

    # Get chart files from previous task
    all_charts = context['ti'].xcom_pull(
        task_ids='create_weather_visualizations',
        key='chart_files'
    )

    if not all_charts:
        logger.warning('No charts available to upload')
        return

    # Get Slack configuration
    bot_token = Variable.get('slack_bot_token', default_var=None)
    channel_id = Variable.get('slack_channel_id', default_var=None)

    if not bot_token:
        logger.warning('Slack bot token not configured, skipping upload')
        return

    # Get plotly HTML charts (interactive)
    plotly_charts = all_charts.get('plotly', {})
    chart_files = [
        plotly_charts.get('dashboard'),
        plotly_charts.get('heatmap')
    ]
    chart_files = [f for f in chart_files if f and os.path.exists(f)]

    if not chart_files:
        logger.warning('No chart files found to upload')
        return

    # Upload to Slack
    notifier = SlackNotifier(bot_token=bot_token)
    results = notifier.upload_weather_charts(
        chart_files=chart_files,
        channels=channel_id,
        location="Seattle Weather"
    )

    # Log results
    success_count = sum(1 for success in results.values() if success)
    logger.info(f'Uploaded {success_count}/{len(results)} charts to Slack')


# Add task to DAG
upload_charts_task = PythonOperator(
    task_id='upload_charts_to_slack',
    python_callable=upload_charts_to_slack,
    dag=dag,
)

# Set dependency: charts must be created first
create_charts_task >> upload_charts_task
```

## Uploading Charts from Docker Container

If the charts are inside the Airflow Docker container:

```bash
# Copy charts from container to host
docker cp airflow-scheduler:/tmp/weather_charts /tmp/

# Set Slack credentials
export SLACK_BOT_TOKEN="xoxb-your-token"
export SLACK_CHANNEL_ID="C1234567890"

# Upload to Slack
python3 upload_charts_to_slack.py
```

## Troubleshooting

### Error: "SLACK_BOT_TOKEN environment variable not set"

**Solution**: Set the bot token:
```bash
export SLACK_BOT_TOKEN="xoxb-your-token-here"
```

### Error: "Chart files not found"

**Cause**: Charts haven't been generated yet or are in the wrong location.

**Solution**:
1. Run the weather_alerts DAG to generate charts
2. Or copy charts from Docker container:
   ```bash
   docker cp airflow-scheduler:/tmp/weather_charts /tmp/
   ```

### Error: "missing_scope" from Slack API

**Cause**: Bot token doesn't have the `files:write` permission.

**Solution**:
1. Go to [https://api.slack.com/apps](https://api.slack.com/apps)
2. Select your app
3. Go to **OAuth & Permissions**
4. Add the `files:write` scope under **Bot Token Scopes**
5. Reinstall the app to your workspace
6. Use the new bot token

### Error: "channel_not_found"

**Cause**: Invalid channel ID or bot not added to channel.

**Solution**:
1. Verify the channel ID is correct (should start with `C`)
2. Invite the bot to the channel:
   - In Slack, go to the channel
   - Type `/invite @Weather Alerts Bot` (or your bot's name)

### Files Upload to DMs Instead of Channel

**Cause**: `SLACK_CHANNEL_ID` not set.

**Solution**: Set the channel ID environment variable:
```bash
export SLACK_CHANNEL_ID="C1234567890"
```

## File Upload Limits

Slack has the following limits for file uploads:

- **Free Workspaces**: 5 GB total storage
- **File Size**: Up to 1 GB per file
- **Rate Limits**: 20+ requests per minute

The weather chart HTML files are typically small (~500 KB each), so limits shouldn't be an issue.

## Security Best Practices

1. **Never commit bot tokens to git**
   - Add `.env` files to `.gitignore`
   - Use environment variables or secret management

2. **Use minimal permissions**
   - Only add `files:write` scope for this feature
   - Don't grant unnecessary permissions

3. **Rotate tokens periodically**
   - Generate new tokens every few months
   - Revoke old tokens in the Slack app settings

4. **Restrict channel access**
   - Only add the bot to channels where charts should be posted
   - Use private channels for sensitive data

## API Reference

### SlackNotifier.upload_file()

Upload a single file to Slack.

**Parameters:**
- `file_path` (str): Path to the file to upload
- `channels` (str, optional): Comma-separated channel IDs
- `title` (str, optional): Title for the file
- `initial_comment` (str, optional): Comment to add with the file
- `thread_ts` (str, optional): Thread timestamp to upload to a thread

**Returns:**
- `bool`: True if successful, False otherwise

### SlackNotifier.upload_weather_charts()

Upload multiple weather chart files.

**Parameters:**
- `chart_files` (List[str]): List of file paths to upload
- `channels` (str, optional): Comma-separated channel IDs
- `location` (str): Location name for the charts (default: "Weather Station")

**Returns:**
- `Dict[str, bool]`: Mapping of file paths to upload status

## See Also

- [Slack Web API Documentation](https://api.slack.com/methods/files.upload)
- [CHART_EXAMPLES.md](CHART_EXAMPLES.md) - Chart documentation
- [README.md](README.md) - Weather alerts DAG overview
