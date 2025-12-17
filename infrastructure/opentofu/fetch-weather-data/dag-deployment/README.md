# Airflow DAG Deployment with OpenTofu

This OpenTofu configuration automates the deployment and configuration of the `fetch_weather_data` Airflow DAG.

## What It Configures

This configuration uses Infrastructure as Code (IaC) to automate:

1. **Airflow Variable**: Sets the `openweather_api_key` variable for secure API key storage
2. **Airflow Connection**: Creates the `openweather_api` HTTP connection to OpenWeatherMap
3. **Verification**: Confirms DuckDB connection exists and DAG is loaded
4. **Optional**: Triggers an initial test run of the DAG
5. **Documentation**: Creates a configuration summary file

## Prerequisites

1. **OpenTofu** installed (v1.6 or later)
   - [OpenTofu Installation Guide](https://opentofu.org/docs/intro/install/)

2. **Airflow running** with docker-compose
   - DuckDB service running
   - weather_observations table created (via previous OpenTofu run)
   - Airflow webserver container accessible via docker exec

3. **OpenWeatherMap API Key**
   - Get free at [OpenWeatherMap](https://openweathermap.org/api)

4. **Docker** installed (for docker exec)

## File Structure

```
infrastructure/opentofu/fetch-weather-data/dag-deployment/
├── main.tf                    # Resource definitions
├── variables.tf               # Variable declarations
├── terraform.tfvars           # Default values
├── outputs.tf                 # Output values
├── README.md                  # This file
└── .dag-config.env            # Generated configuration reference
```

## Quick Start

### Step 1: Navigate to Configuration Directory

```bash
cd infrastructure/opentofu/fetch-weather-data/dag-deployment
```

### Step 2: Initialize OpenTofu

```bash
tofu init
```

### Step 3: Set Your API Key

You have several options to provide your OpenWeatherMap API key:

**Option A: Command Line (Recommended for One-Time Use)**
```bash
tofu plan -var="openweather_api_key=YOUR_ACTUAL_API_KEY"
tofu apply -var="openweather_api_key=YOUR_ACTUAL_API_KEY"
```

**Option B: Environment Variable**
```bash
export TF_VAR_openweather_api_key="YOUR_ACTUAL_API_KEY"
tofu plan
tofu apply
```

**Option C: Create .auto.tfvars File (Gitignored)**
```bash
cat > terraform.auto.tfvars << 'EOF'
openweather_api_key = "YOUR_ACTUAL_API_KEY"
EOF

tofu plan
tofu apply
```

### Step 4: Review the Plan

```bash
tofu plan
```

You should see:
- Setting openweather_api_key variable
- Creating openweather_api connection
- Verifying duckdb_connection
- Verifying DAG loaded
- Optional test run (if enabled)

### Step 5: Apply Configuration

```bash
tofu apply
```

When prompted, type `yes` to confirm.

### Step 6: Verify Deployment

You should see output showing:
- Deployment status
- DAG location and schedule
- Next steps
- DuckDB verification commands

## Configuration Details

### Variables

#### openweather_api_key (Required)
- **Type**: String (sensitive)
- **Description**: Your OpenWeatherMap API key
- **Required**: Yes
- **Validation**: Must not be empty

#### airflow_webserver_container
- **Type**: String
- **Description**: Docker container name for Airflow webserver
- **Default**: `airflow-webserver-1`
- **Optional**: Yes

#### openweather_api_host
- **Type**: String
- **Description**: OpenWeatherMap API host URL
- **Default**: `https://api.openweathermap.org`
- **Optional**: Yes
- **Validation**: Must be HTTPS URL

#### openweather_api_port
- **Type**: Number
- **Description**: OpenWeatherMap API port
- **Default**: `443`
- **Optional**: Yes
- **Validation**: Must be between 1-65535

#### trigger_test_run
- **Type**: Boolean
- **Description**: Whether to trigger a test DAG run
- **Default**: `false`
- **Optional**: Yes

### Resources Created

#### Resource 1: Set OpenWeatherMap API Key
- **ID**: `null_resource.set_openweather_api_key`
- **Action**: Sets Airflow variable via `airflow variables set` command
- **Trigger**: Re-runs if API key changes

#### Resource 2: Create HTTP Connection
- **ID**: `null_resource.create_openweather_connection`
- **Action**: Creates/updates Airflow connection via `airflow connections add` command
- **Features**: Deletes existing connection first (idempotent)

#### Resource 3: Verify DuckDB Connection
- **ID**: `null_resource.verify_duckdb_connection`
- **Action**: Checks that duckdb_connection exists
- **Purpose**: Ensures database connectivity before DAG runs

#### Resource 4: Verify DAG Loaded
- **ID**: `null_resource.verify_dag_loaded`
- **Action**: Verifies fetch_weather_data DAG is parsed by Airflow
- **Purpose**: Ensures DAG files are detected

#### Resource 5: Optional Test Run
- **ID**: `null_resource.trigger_test_dag_run`
- **Action**: Triggers initial DAG test run (if `trigger_test_run = true`)
- **Enabled**: Only when `trigger_test_run` is set

#### Resource 6: Configuration Summary
- **ID**: `null_resource.create_dag_config_summary`
- **Action**: Creates `.dag-config.env` file with configuration reference
- **Location**: Same directory as main.tf

## Usage Examples

### Deploy with API Key on Command Line

```bash
tofu apply -var="openweather_api_key=abc123def456xyz789"
```

### Deploy with Test Run Enabled

```bash
tofu apply \
  -var="openweather_api_key=YOUR_KEY" \
  -var="trigger_test_run=true"
```

### Deploy with Custom Airflow Container Name

```bash
tofu apply \
  -var="openweather_api_key=YOUR_KEY" \
  -var="airflow_webserver_container=my-custom-airflow-webserver"
```

### Deploy with Different API Host

```bash
tofu apply \
  -var="openweather_api_key=YOUR_KEY" \
  -var="openweather_api_host=https://custom-api.openweathermap.org"
```

## Verification

### Verify Airflow Variable Set

```bash
docker exec airflow-webserver-1 airflow variables get openweather_api_key
```

Expected output: Your API key

### Verify Connection Created

```bash
docker exec airflow-webserver-1 airflow connections get openweather_api
```

Expected output: Connection details with HTTP type and OpenWeatherMap host

### Verify DAG Loaded

```bash
docker exec airflow-webserver-1 airflow dags list | grep fetch_weather_data
```

Expected output: `fetch_weather_data` DAG listed

### Check DuckDB Connection

```bash
docker exec airflow-webserver-1 airflow connections get duckdb_connection
```

Expected output: DuckDB connection details

### Verify Data in DuckDB

```bash
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck \
  -c "SELECT COUNT(*) as total_observations FROM weather_observations;"
```

## Workflow: From Deployment to Data

1. **OpenTofu applies configuration**
   - API key set in Airflow Variable
   - HTTP connection created
   - Verifications performed

2. **User enables DAG in Airflow UI**
   - Go to http://localhost:8080
   - Find `fetch_weather_data` DAG
   - Toggle DAG ON

3. **DAG executes on schedule or manual trigger**
   - Fetches weather data from API
   - Transforms to database format
   - Inserts into DuckDB

4. **Data available for analysis**
   - Query weather_observations table
   - Use in analytics/reports
   - Monitor trends

## Troubleshooting

### Error: "API key must not be empty"

**Cause**: You didn't provide the openweather_api_key variable

**Solution**:
```bash
tofu apply -var="openweather_api_key=YOUR_ACTUAL_KEY"
```

### Error: "Container not found"

**Cause**: Airflow webserver container name is incorrect

**Solution**: Check container name and pass correct name:
```bash
docker ps | grep airflow-webserver

# Then use correct name:
tofu apply -var="openweather_api_key=YOUR_KEY" \
  -var="airflow_webserver_container=CORRECT_NAME"
```

### Error: "Connection to server at localhost port 15432 failed"

**Cause**: DuckDB service not running

**Solution**: Start DuckDB:
```bash
cd infrastructure/docker
docker-compose up -d duckdb
```

### "duckdb_connection not found" Warning

**Cause**: DuckDB connection not created in Airflow yet

**Solution**: Create it manually via Airflow UI or OpenTofu duckdb configuration:
```bash
cd ../duckdb-connection
tofu apply
```

### DAG Not Appearing in Airflow

**Cause**: Airflow hasn't parsed DAG files yet

**Solution**:
- Wait 30-60 seconds for Airflow to detect files
- Force DAG parsing: `docker exec airflow-webserver-1 airflow dags list`
- Check DAG file syntax: `python -m py_compile ../../../dags/fetch-weather-data/weather_dag.py`

## Cleanup

### Destroy OpenTofu Configuration

```bash
tofu destroy
```

This will:
- Delete Airflow Variable (openweather_api_key)
- Delete Airflow Connection (openweather_api)
- Preserve DAG files (manual deletion required)
- Preserve DuckDB data

### Manually Clean Up

To manually delete resources:

```bash
# Delete Airflow Variable
docker exec airflow-webserver-1 airflow variables delete openweather_api_key

# Delete Connection
docker exec airflow-webserver-1 airflow connections delete openweather_api

# Delete configuration summary
rm -f .dag-config.env
```

## Advanced Usage

### Store API Key in .auto.tfvars

Create file `.auto.tfvars` (automatically loaded, gitignored):
```hcl
openweather_api_key = "your-secret-api-key"
```

Then just run:
```bash
tofu apply
```

### Use Environment Variable

```bash
export TF_VAR_openweather_api_key="your-api-key"
tofu apply
```

### Customize for Multiple Locations

To add support for multiple locations, modify `terraform.tfvars`:
```hcl
# Add variables for additional locations
# Then update DAG deployment to handle multiple locations
```

### Integrate with CI/CD

Example GitHub Actions workflow:
```yaml
- name: Deploy Airflow DAG with OpenTofu
  env:
    TF_VAR_openweather_api_key: ${{ secrets.OPENWEATHER_API_KEY }}
  run: |
    cd infrastructure/opentofu/fetch-weather-data/dag-deployment
    tofu init
    tofu apply -auto-approve
```

## Security Best Practices

1. **Never commit API key to git**
   - Use environment variables
   - Use .auto.tfvars (add to .gitignore)
   - Use command-line -var flag

2. **Mark sensitive values**
   - API key is marked sensitive in variables
   - Won't appear in console output

3. **Use strong API key**
   - Get from official OpenWeatherMap
   - Regenerate if compromised

4. **Limit container access**
   - Ensure docker access is restricted
   - Only expose Airflow on localhost

5. **Monitor DAG execution**
   - Review logs regularly
   - Monitor API usage
   - Set up alerts for failures

## References

- [OpenTofu Documentation](https://opentofu.org/docs/)
- [OpenWeatherMap API](https://openweathermap.org/api)
- [Airflow CLI Commands](https://airflow.apache.org/docs/apache-airflow/stable/cli-and-env-variables-ref.html)
- [Airflow Variables](https://airflow.apache.org/docs/apache-airflow/stable/concepts/variables.html)
- [Airflow Connections](https://airflow.apache.org/docs/apache-airflow/stable/concepts/connections.html)
- [DuckDB Documentation](https://duckdb.org/)
