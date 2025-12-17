# Slack Integration - Quick Start (2 Minutes)

Get Slack notifications for weather alerts and reports in 2 minutes.

## Step 1: Create Slack Webhook (1 minute)

1. Go to https://api.slack.com/apps
2. Click **Create New App** → **From scratch**
3. Name: "Airflow Weather Alerts"
4. Select your workspace → **Create App**
5. In the left sidebar, click **Incoming Webhooks**
6. Toggle **Activate Incoming Webhooks** to **ON**
7. Click **Add New Webhook to Workspace**
8. Select a channel (e.g., #alerts) → **Allow**
9. **Copy the Webhook URL** - looks like: `https://hooks.slack.com/services/T.../B.../XXX...`

## Step 2: Configure Airflow (1 minute)

### Option A: Environment Variable (Recommended)

Edit `infrastructure/docker/.env`:
```
SLACK_WEBHOOK_URL=https://hooks.slack.com/services/T.../B.../XXX...
```

Restart containers:
```bash
docker-compose down
docker-compose up -d
```

### Option B: Airflow UI

1. Open http://localhost:8080
2. **Admin** → **Variables** → **Create**
3. Key: `slack_webhook_url`
4. Value: `https://hooks.slack.com/services/T.../B.../XXX...`
5. **Save**

## Step 3: Test It

1. Go to http://localhost:8080
2. Find the `fetch_weather_data` DAG
3. Click the play icon to trigger it
4. Check your Slack channel - alerts will appear when extreme weather is detected!

## That's It! 🎉

Your Airflow DAGs will now send:
- **Alerts** when extreme weather conditions occur (cold < 0°C, heat > 40°C, wind > 50 mph)
- **Reports** with 48-hour weather summaries

## Need Help?

See [SLACK-SETUP.md](SLACK-SETUP.md) for detailed information.

### Common Issues

**Messages not appearing?**
- Check webhook URL is correctly copied (no extra spaces)
- Verify the webhook was created for the right channel
- Test manually: `curl -X POST <webhook-url> -H 'Content-Type: application/json' -d '{"text":"Test"}'`

**Configuration not being picked up?**
- If using `.env`: Restart Docker
- If using UI Variables: Refresh the browser

For more help, see [Troubleshooting](SLACK-SETUP.md#troubleshooting) section in the full guide.
