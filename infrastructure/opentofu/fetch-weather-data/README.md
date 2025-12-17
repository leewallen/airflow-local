# DuckDB Weather Observations Table - OpenTofu Configuration

This OpenTofu configuration provisions the `weather_observations` table in DuckDB for storing OpenWeatherMap API data.

## Overview

The configuration uses OpenTofu to execute a SQL DDL file that creates a weather observations table in DuckDB (via MyDuck Server's PostgreSQL compatibility layer).

## Prerequisites

Before running this configuration, ensure you have:

1. **Docker Compose running** with DuckDB service active:
   ```bash
   cd infrastructure/docker
   docker-compose up -d
   ```

2. **OpenTofu installed** (v1.6 or later):
   - [OpenTofu Installation Guide](https://opentofu.org/docs/intro/install/)

3. **PostgreSQL client (`psql`) installed**:
   - macOS: `brew install postgresql`
   - Ubuntu/Debian: `sudo apt-get install postgresql-client`
   - Windows: [PostgreSQL Downloads](https://www.postgresql.org/download/windows/)

## File Structure

```
infrastructure/opentofu/fetch-weather-data/
├── main.tf              # Core configuration (null_resource with local-exec)
├── variables.tf         # Variable definitions
├── terraform.tfvars     # Default values for local development
├── outputs.tf           # Output values
└── README.md            # This file
```

Related files:
```
infrastructure/sql/fetch-weather-data/duckdb/ddl/
└── create_weather_observations.sql  # DDL file executed by this configuration
```

## Configuration Details

### How It Works

1. The `null_resource` executes a `local-exec` provisioner
2. The provisioner runs `psql` command to connect to DuckDB
3. The DDL SQL file is executed to create the table
4. Changes to the SQL file trigger a re-run of the configuration

### Database Credentials

Default credentials (match docker-compose.yml):
- **Host**: localhost
- **Port**: 15432 (DuckDB PostgreSQL protocol port)
- **Database**: myduck (MyDuck Server default database)
- **User**: postgres
- **Password**: duckdb

## Usage

### Step 1: Initialize OpenTofu

```bash
cd infrastructure/opentofu/fetch-weather-data
tofu init
```

This downloads the required providers and initializes the working directory.

### Step 2: Plan the Changes

```bash
tofu plan
```

This shows what will be executed without making any changes. You should see:
- "null_resource.create_weather_table will be created"

### Step 3: Apply the Configuration

```bash
tofu apply
```

When prompted, type `yes` to confirm.

This will:
1. Execute the DDL SQL file via psql
2. Create the `weather_observations` table in DuckDB
3. Create indexes on the table for query performance
4. Display output with the connection string

### Step 4: Verify the Table Was Created

```bash
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck -c "\dt weather_observations"
```

You should see:
```
           List of relations
 Schema |        Name        | Type  |  Owner
--------+--------------------+-------+---------
 public | weather_observations | table | postgres
```

## Customization

To use different database credentials:

### Option 1: Update terraform.tfvars
```hcl
db_host     = "your-host"
db_port     = 5432
db_name     = "your_database"
db_user     = "your_user"
db_password = "your_password"
```

### Option 2: Pass variables via command line
```bash
tofu apply -var="db_host=your-host" -var="db_password=your_password"
```

### Option 3: Set environment variables
```bash
export TF_VAR_db_host="your-host"
export TF_VAR_db_password="your_password"
tofu apply
```

## Table Details

The configuration creates the `weather_observations` table with:
- **Columns**: 25+ fields for storing weather data
- **Primary Key**: Auto-incrementing observation_id
- **Indexes**:
  - On observation_time (for time-series queries)
  - On latitude/longitude (for location-based queries)
  - On created_at (for audit trail)

See `infrastructure/sql/fetch-weather-data/duckdb/ddl/create_weather_observations.sql` for complete schema details.

## Using the Table with Airflow

Once the table is created, configure a connection in Airflow to use it:

1. Go to Airflow Admin → Connections
2. Create new connection with:
   - **Connection ID**: `duckdb_connection`
   - **Connection Type**: PostgreSQL
   - **Host**: `duckdb` (from docker-compose network)
   - **Port**: `5432` (internal port)
   - **Database**: `myduck`
   - **Login**: `postgres`
   - **Password**: `duckdb`

Then use in DAGs:
```python
from airflow.providers.postgres.hooks.postgres import PostgresHook

hook = PostgresHook(postgres_conn_id='duckdb_connection')
result = hook.get_records("SELECT * FROM weather_observations LIMIT 10")
print(result)
```

Example DAG snippet:
```python
from airflow import DAG
from airflow.providers.postgres.operators.postgres import PostgresOperator
from datetime import datetime

with DAG(
    'query_weather_data',
    start_date=datetime(2024, 1, 1),
    catchup=False,
) as dag:
    query_weather = PostgresOperator(
        task_id='query_weather_observations',
        postgres_conn_id='duckdb_connection',
        sql='SELECT COUNT(*) as total_observations FROM weather_observations;',
    )
```

## Troubleshooting

### Error: "could not connect to server"
- Ensure DuckDB service is running: `docker-compose ps`
- Check port 15432 is accessible: `nc -zv localhost 15432`

### Error: "psql: command not found"
- Install PostgreSQL client as described in Prerequisites

### Error: "permission denied" on SQL file
- Ensure you have read access to the SQL file
- Check the path in main.tf is correct

### Table already exists error
- The DDL file includes `DROP TABLE IF EXISTS` to handle this
- Run `tofu apply` again to update the table

## Cleanup

To remove the OpenTofu state (but keep the table):
```bash
tofu destroy
```

To also drop the table, manually execute:
```bash
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck -c "DROP TABLE IF EXISTS weather_observations CASCADE;"
```

## Advanced

### Using with Remote State

For multi-user or CI/CD deployments, configure remote state in `main.tf`:
```hcl
terraform {
  backend "s3" {
    bucket         = "your-bucket"
    key            = "airflow/duckdb/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
  }
}
```

### Adding More SQL Files

To execute additional SQL files (migrations, seed data, etc.):

1. Create new SQL files in `infrastructure/sql/fetch-weather-data/duckdb/`
2. Add new `null_resource` blocks in `main.tf`
3. Use `depends_on` to control execution order

Example:
```hcl
resource "null_resource" "seed_data" {
  provisioner "local-exec" {
    command = "PGPASSWORD=${var.db_password} psql -h ${var.db_host} -p ${var.db_port} -U ${var.db_user} -d ${var.db_name} -f ${path.module}/../../sql/fetch-weather-data/duckdb/seed/data.sql"
  }
  depends_on = [null_resource.create_weather_table]
}
```

## References

- [OpenTofu Documentation](https://opentofu.org/docs/)
- [OpenTofu null_resource](https://registry.terraform.io/providers/hashicorp/null/latest/docs/resources/resource)
- [DuckDB Documentation](https://duckdb.org/)
- [MyDuck Server](https://github.com/apecloud/myduckserver)
