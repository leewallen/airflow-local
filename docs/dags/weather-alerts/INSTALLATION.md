# Weather Visualization Installation Guide

This guide explains how to set up the weather data visualization feature in the weather_alerts DAG.

## Required Python Packages

The chart generation feature requires the following Python packages to be installed in all Airflow containers:

- **matplotlib** (>=3.7.0) - Static PNG charts
- **plotly** (>=5.18.0) - Interactive HTML charts
- **seaborn** (>=0.13.0) - Statistical visualizations
- **pandas** (>=2.0.0) - Data processing

## Automatic Installation

The packages are **automatically installed** when you run the restart script:

```bash
./restart-airflow.sh
```

The script will install all required packages in these containers:
- `airflow-scheduler`
- `airflow-worker` (where tasks execute)
- `airflow-webserver`
- `airflow-triggerer`

## Manual Installation

If you need to install the packages manually without restarting Airflow:

```bash
# Install in all containers at once
for container in airflow-scheduler airflow-worker airflow-webserver airflow-triggerer; do
  docker exec $container pip install matplotlib plotly seaborn pandas
done
```

Or install in individual containers:

```bash
# Worker container (most important - where tasks run)
docker exec airflow-worker pip install matplotlib plotly seaborn pandas

# Scheduler container
docker exec airflow-scheduler pip install matplotlib plotly seaborn pandas

# Webserver container
docker exec airflow-webserver pip install matplotlib plotly seaborn pandas

# Triggerer container
docker exec airflow-triggerer pip install matplotlib plotly seaborn pandas
```

## Verify Installation

Check that packages are installed correctly:

```bash
# Test in worker container (where DAG tasks execute)
docker exec airflow-worker python -c "import matplotlib; import plotly; import seaborn; import pandas; print('✓ All packages installed')"
```

Expected output:
```
✓ All packages installed
```

## Troubleshooting

### Import Errors in DAG Logs

If you see errors like:
```
ERROR - matplotlib not installed. Install with: pip install matplotlib
ERROR - plotly not installed. Install with: pip install plotly
ERROR - seaborn not installed. Install with: pip install seaborn
```

**Solution**: Install packages in the **worker** container specifically:
```bash
docker exec airflow-worker pip install matplotlib plotly seaborn pandas
```

### Packages Not Persisting After Restart

The packages are installed in the running containers and will be **lost** when containers are recreated.

**Solution**: Always use `./restart-airflow.sh` which automatically reinstalls packages, or update your container image to include these packages.

### Permission Errors

If you get permission denied errors:

```bash
# Use pip with --user flag
docker exec airflow-worker pip install --user matplotlib plotly seaborn pandas

# Or use the full path to pip
docker exec airflow-worker /home/airflow/.local/bin/pip install matplotlib plotly seaborn pandas
```

## Making Packages Permanent

### Option 1: Use restart-airflow.sh (Recommended)

The `restart-airflow.sh` script has been updated to automatically install visualization packages. Simply run it whenever you restart Airflow:

```bash
./restart-airflow.sh
```

### Option 2: Custom Dockerfile (Advanced)

For a more permanent solution, create a custom Airflow image:

1. Create a `Dockerfile` in the project root:

```dockerfile
FROM apache/airflow:2.10.4

# Install visualization packages
RUN pip install --no-cache-dir \
    matplotlib>=3.7.0 \
    plotly>=5.18.0 \
    seaborn>=0.13.0 \
    pandas>=2.0.0
```

2. Update your `docker-compose.yml` to use the custom image:

```yaml
services:
  airflow-webserver:
    build: .
    # ... rest of config

  airflow-scheduler:
    build: .
    # ... rest of config

  airflow-worker:
    build: .
    # ... rest of config
```

3. Rebuild containers:

```bash
docker-compose build
docker-compose up -d
```

### Option 3: Requirements File Mount

Mount a requirements file into the container:

1. Create `airflow-requirements.txt`:

```txt
matplotlib>=3.7.0
plotly>=5.18.0
seaborn>=0.13.0
pandas>=2.0.0
```

2. Add volume mount in `docker-compose.yml`:

```yaml
volumes:
  - ./airflow-requirements.txt:/requirements.txt
```

3. Add install command to entrypoint or init script.

## Testing the Installation

After installing packages, test the chart generation:

```bash
# Test the visualization function directly
docker exec airflow-worker python -c "
import sys
sys.path.insert(0, '/opt/airflow/dags')
from common.weather_visualizations import prepare_weather_dataframe
print('✓ Visualization module loaded successfully')
"
```

Expected output:
```
✓ Visualization module loaded successfully
```

## Monitoring Package Status

Check which packages are installed in each container:

```bash
# List all visualization packages
docker exec airflow-worker pip list | grep -E "matplotlib|plotly|seaborn|pandas"
```

Example output:
```
matplotlib    3.7.2
pandas        2.0.3
plotly        5.18.0
seaborn       0.13.0
```

## Package Versions

The following versions are recommended and tested:

| Package | Minimum Version | Tested Version |
|---------|----------------|----------------|
| matplotlib | 3.7.0 | 3.7.2 |
| plotly | 5.18.0 | 5.18.0 |
| seaborn | 0.13.0 | 0.13.0 |
| pandas | 2.0.0 | 2.0.3 |

## Dependencies

These packages have their own dependencies that will be automatically installed:

- **numpy** (required by matplotlib, pandas, seaborn)
- **pillow** (required by matplotlib for image handling)
- **scipy** (required by seaborn for statistical functions)
- **kaleido** (optional, for plotly static image export)

## Installation on Different Environments

### Local Development (macOS/Linux)

```bash
# Install in virtual environment
python -m venv venv
source venv/bin/activate
pip install matplotlib plotly seaborn pandas
```

### Production Deployment

For production, include these packages in your Airflow image or requirements file that gets installed during deployment.

## Uninstalling

If you need to remove the packages:

```bash
docker exec airflow-worker pip uninstall -y matplotlib plotly seaborn
```

Note: This will disable chart generation but won't affect other DAG functionality.

## Support

For issues:

1. Check logs: `docker logs airflow-worker | grep -i "import\|error"`
2. Verify installation: `docker exec airflow-worker pip list | grep matplotlib`
3. Reinstall: Run `./restart-airflow.sh`

## See Also

- [CHART_EXAMPLES.md](CHART_EXAMPLES.md) - Detailed chart documentation
- [README.md](README.md) - Weather alerts DAG overview
- [requirements.txt](../../requirements.txt) - Project dependencies
