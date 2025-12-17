# Airflow Local - Learning & Experimentation Project

<div align="center">
  <img src="airflow-experiment.jpg" align="left" width="65" alt="Airflow Logo" style="margin-right: 20px;" />
</div>

A local Apache Airflow deployment for learning and experimentation, built with the assistance of Claude Code. This project serves as a hands-on environment for exploring workflow orchestration, data pipelines, and smart home automation.

## Project Purpose

This is a **learning and experimentation project** with two primary goals:

1. **Learning Apache Airflow** - Understanding workflow orchestration, DAG development, scheduling, and data pipeline patterns
2. **Experimenting with Claude Code** - Exploring AI-assisted development, infrastructure as code, and automation workflows

The project implements real-world use cases including weather monitoring, data visualization, and Philips Hue smart home integration.

## Features

### Weather Monitoring & Analytics
- **Weather Data Collection** - Fetches current weather observations every 30 minutes via OpenWeatherMap API
- **Data Storage** - Stores historical weather data in DuckDB for analysis
- **Weather Alerts** - Sends Slack notifications for extreme weather conditions
- **Visualizations** - Generates charts and reports using matplotlib, plotly, and seaborn
- **Aggregate Reports** - Creates 14-day weather summaries with visual analytics

### Smart Home Automation
- **Philips Hue Integration** - Controls smart lights via Hue Bridge API
- **Christmas Lights Automation** - Separate schedules for inside/outside Christmas lights
  - Inside lights: 4 PM - 11 PM Pacific (configurable)
  - Outside lights: 4 PM - 11 PM Pacific (configurable)
- **Hue State Monitoring** - Tracks light state changes every 15 minutes for analytics

### Infrastructure
- **Docker Compose** - Containerized Airflow deployment with all dependencies
- **OpenTofu/Terraform** - Infrastructure as Code for reproducible deployments
- **DuckDB** - Embedded analytical database for weather and Hue state data
- **HashiCorp Vault** - Secrets management (dev mode)
- **MailHog** - Local SMTP testing
- **Slack Integration** - Notifications and file uploads

## Technology Stack

- **Apache Airflow** - Workflow orchestration platform
- **Python 3.11** - DAG development and data processing
- **Docker & Docker Compose** - Containerization
- **OpenTofu** - Infrastructure as Code (Terraform-compatible)
- **DuckDB** - Analytical database
- **PostgreSQL** - Airflow metadata database
- **Redis** - Celery backend
- **Philips Hue API** - Smart home integration
- **OpenWeatherMap API** - Weather data source

## Project Structure

```
.
├── dags/                           # Airflow DAGs
│   ├── christmas-lights/          # Christmas lights automation
│   ├── common/                    # Shared utilities (Hue, Slack, Vault)
│   ├── fetch-weather-data/        # Weather data collection
│   ├── hue-state/                 # Hue state monitoring
│   └── weather-alerts/            # Weather alerts & visualizations
├── infrastructure/                 # Infrastructure as Code
│   ├── docker/                    # Docker Compose configuration
│   ├── opentofu/                  # OpenTofu modules and configuration
│   ├── migrations/                # Database schema migrations
│   └── sql/                       # SQL DDL scripts
├── scripts/                       # Utility scripts
│   ├── bootstrap.sh               # Initial setup
│   ├── deploy.sh                  # Deployment automation
│   └── weather_aggregate_report.sh # Report generation
├── docs/                          # Documentation
├── tests/                         # Unit and integration tests
└── config/                        # Configuration examples

```

## Getting Started

### Prerequisites

- Docker Desktop (macOS with Apple Silicon M1/M2/M3)
- OpenTofu or Terraform
- Git
- (Optional) Philips Hue Bridge for smart home features
- (Optional) Slack workspace for notifications

### Quick Start

1. **Clone the repository:**
   ```bash
   git clone git@github.com:leewallen/airflow-local.git
   cd airflow-local
   ```

2. **Configure secrets:**
   ```bash
   cp infrastructure/opentofu/terraform.tfvars.example infrastructure/opentofu/terraform.tfvars
   # Edit terraform.tfvars with your API keys and settings
   ```

3. **Deploy with OpenTofu:**
   ```bash
   cd infrastructure/opentofu
   tofu init
   tofu apply
   ```

4. **Access Airflow:**
   - Web UI: http://localhost:8080
   - Username: `airflow`
   - Password: `airflow123` (change in terraform.tfvars)

### Alternative: Manual Setup

```bash
# Use the restart script for quick setup
./restart-airflow.sh
```

## Configuration

### Weather Monitoring
- **OpenWeather API Key**: Sign up at https://openweathermap.org/api
- **Location**: Configure latitude/longitude in `terraform.tfvars`
- **Schedule**: Modify `fetch_weather_schedule` variable (default: every 30 minutes)

### Christmas Lights
- **Inside Lights**: Set `christmas_lights_inside_group_id` to your Hue group ID
- **Outside Lights**: Set `christmas_lights_outside_group_id` to your Hue group ID
- **Schedules**: Customize on/off times via Airflow Variables or terraform.tfvars

### Slack Integration
- **Webhook URL**: Create incoming webhook at https://api.slack.com/messaging/webhooks
- **Bot Token**: For file uploads (charts), create bot with `files:write` scope
- **Channel ID**: Target channel for notifications

## DAG Overview

| DAG Name | Schedule | Purpose |
|----------|----------|---------|
| `fetch_weather_data` | Every 30 min | Fetch current weather observations |
| `weather_alerts` | On weather data | Send alerts for extreme conditions |
| `christmas_lights_inside_turn_on` | 4 PM daily | Turn on inside Christmas lights |
| `christmas_lights_inside_turn_off` | 11 PM daily | Turn off inside Christmas lights |
| `christmas_lights_outside_turn_on` | 4 PM daily | Turn on outside Christmas lights |
| `christmas_lights_outside_turn_off` | 11 PM daily | Turn off outside Christmas lights |
| `fetch_hue_state_data` | Every 15 min | Monitor Hue light states |

## Learning Outcomes

### Airflow Concepts Explored
- DAG development and scheduling
- Task dependencies and execution
- Variable and connection management
- XCom for inter-task communication
- Error handling and retries
- Timezone-aware scheduling

### Infrastructure Patterns
- Infrastructure as Code with OpenTofu
- Container orchestration with Docker Compose
- Secrets management strategies
- Database migrations
- Environment configuration

### Claude Code Collaboration
- AI-assisted code generation
- Infrastructure design discussions
- Debugging and troubleshooting
- Documentation creation
- Best practices implementation

## Key Files

- `restart-airflow.sh` - Complete system restart with configuration
- `infrastructure/opentofu/terraform.tfvars` - Configuration (not in git)
- `infrastructure/docker/.env` - Environment variables (not in git)
- `.gitignore` - Protects secrets from being committed

## Security

**Important:** This is a learning project running locally. Secrets are managed via:
- `.gitignore` excludes `terraform.tfvars` and `.env` files
- Vault integration (dev mode) for secret storage patterns
- Environment variable injection for containers

**Never commit secrets to git.** All API keys and credentials should be in local-only files.

## Data Storage

### DuckDB Tables
- **weather_observations** - Historical weather data with indexes on time, conditions
- **hue_state_observations** - Hue light state changes with full metadata

### Query Examples
```sql
-- Daily temperature ranges
SELECT DATE(observation_time) as date,
       MIN(temperature) as min_temp,
       MAX(temperature) as max_temp
FROM weather_observations
GROUP BY DATE(observation_time)
ORDER BY date DESC;

-- Light usage by day
SELECT DATE(observation_time) as date,
       COUNT(*) as state_changes,
       SUM(CASE WHEN "on" = true THEN 1 ELSE 0 END) as times_on
FROM hue_state_observations
GROUP BY DATE(observation_time);
```

## Troubleshooting

### Airflow won't start
```bash
# Check container status
docker ps -a

# View logs
docker logs airflow-scheduler
docker logs airflow-webserver

# Restart everything
./restart-airflow.sh
```

### DAGs not appearing
- Wait 60 seconds (DAG discovery interval)
- Check DAG file syntax: `docker exec airflow-webserver airflow dags list`
- Review scheduler logs for errors

### Hue Bridge not connecting
- Verify Hue proxy is running: `lsof -i :8889`
- Check bridge IP in terraform.tfvars
- Start proxy: `python3 scripts/hue_proxy.py`

## Documentation

Additional documentation in `docs/markdown/`:
- [Local Setup Guide](docs/markdown/local-setup.md)
- [Architecture Overview](docs/markdown/architecture.md)
- [Slack Setup](docs/markdown/SLACK-SETUP.md)
- [Hue Integration](docs/markdown/HUE-ARCHITECTURE.md)

## Future Enhancements

Potential areas for continued learning:
- [ ] Kubernetes deployment (k3s)
- [ ] GitHub Actions CI/CD
- [ ] Custom Airflow operators
- [ ] Advanced data transformations
- [ ] ML model training pipelines
- [ ] More complex scheduling patterns
- [ ] Sensor-based workflows

## Contributing

This is a personal learning project, but suggestions and ideas are welcome! Feel free to:
- Open issues for bugs or enhancement ideas
- Share your own experiments
- Suggest learning resources

## Acknowledgments

- Built with assistance from **Claude Code** (Anthropic's AI coding assistant)
- Apache Airflow community for excellent documentation
- OpenTofu community for maintaining open-source IaC
- Philips Hue for smart home API access

## License

This project is for educational and personal use. See individual component licenses for third-party software.

---

**Note:** This is a learning and experimentation project. Code quality and architecture decisions prioritize learning outcomes over production-readiness.
