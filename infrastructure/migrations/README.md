# Database Migrations

This directory contains versioned SQL migration files for DuckDB schema management.

## Overview

Migrations are applied sequentially in numerical order to ensure consistent schema across environments. Each migration is idempotent (safe to run multiple times).

## Migration Files

### 001_create_weather_observations.sql

**Purpose**: Create the initial weather_observations table

**Contains**:
- `weather_observations` table definition
- Column definitions for weather data
- Primary key (observation_id)
- Indexes for common queries
- Constraints and defaults

**Schema**:
```sql
CREATE TABLE weather_observations (
    observation_id INTEGER PRIMARY KEY DEFAULT nextval('observation_id_seq'),
    location VARCHAR(100),
    temperature FLOAT,
    humidity INTEGER,
    ...
)
```

**Applied**: First deployment

## Migration Naming Convention

```
NNN_description.sql
 ↑   ↑
 │   └── Descriptive name (lowercase, underscores)
 └────── Sequential number (001, 002, etc.)
```

### Rules

1. **Sequential numbering** - Use 001, 002, 003, etc.
2. **Descriptive names** - Clearly state what the migration does
3. **Lowercase** - Use lowercase and underscores
4. **One responsibility** - Each migration does one logical change
5. **Idempotent** - Use `CREATE TABLE IF NOT EXISTS`, etc.

## Adding Migrations

### Step 1: Determine Next Number

```bash
ls infrastructure/migrations/ | sort | tail -1
# Example output: 003_add_audit_columns.sql
# Next number: 004
```

### Step 2: Create Migration File

```bash
touch infrastructure/migrations/004_your_description.sql
```

### Step 3: Write SQL

Use idempotent SQL:

```sql
-- BAD - will fail if table already exists
CREATE TABLE my_table (id INTEGER);

-- GOOD - safe to run multiple times
CREATE TABLE IF NOT EXISTS my_table (
    id INTEGER PRIMARY KEY
);

-- Adding columns
ALTER TABLE my_table ADD COLUMN IF NOT EXISTS new_column VARCHAR;
```

### Step 4: Test Locally

```bash
# Apply the migration
bash scripts/init-db.sh

# Verify the change
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck \
  -c "\d+ table_name"
```

### Step 5: Commit and Push

```bash
git add infrastructure/migrations/004_your_description.sql
git commit -m "Add migration: your description"
git push
```

## Applying Migrations

### Automatic (via init script)

```bash
bash scripts/init-db.sh
```

This applies all migrations in order, creating tables if they don't exist.

### Manual

```bash
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck \
  -f infrastructure/migrations/001_create_weather_observations.sql
```

### Within Application

Migrations are typically applied:
1. **On first deployment** - via bootstrap scripts
2. **On schema updates** - before deploying new code
3. **In CI/CD** - as part of deployment pipeline

## Best Practices

### 1. One Logical Change Per File

✅ Good: `002_create_indexes.sql` - just indexes
❌ Bad: `002_create_indexes_and_add_column.sql` - multiple changes

### 2. Use Idempotent SQL

```sql
-- Safe to run multiple times
CREATE TABLE IF NOT EXISTS weather_observations (
    id INTEGER PRIMARY KEY
);

-- Safe to run multiple times
ALTER TABLE weather_observations
  ADD COLUMN IF NOT EXISTS region VARCHAR;
```

### 3. Include Comments

```sql
-- Migration 003: Add audit columns for tracking changes
-- These columns track when records were created/modified

CREATE TABLE IF NOT EXISTS weather_observations_audit (
    observation_id INTEGER,
    change_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    change_type VARCHAR(10),  -- INSERT, UPDATE, DELETE
    PRIMARY KEY (observation_id, change_timestamp)
);
```

### 4. Test Schema Changes

Before committing, test your migration:

```bash
# Apply migration
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck \
  -f infrastructure/migrations/00X_new_migration.sql

# Verify it worked
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck \
  -c "\d table_name"

# Test again (idempotency)
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck \
  -f infrastructure/migrations/00X_new_migration.sql
```

### 5. Document Complex Changes

```sql
-- Migration 005: Add time series optimization
--
-- This migration creates:
-- 1. Partitioned weather_observations_daily table
-- 2. Trigger to automatically partition by date
-- 3. Index on (observation_date, location) for time-range queries
--
-- Performance impact: +5% storage, +40% faster date-range queries

CREATE TABLE IF NOT EXISTS weather_observations_daily (
    -- ... schema ...
);

-- Add trigger for automatic partitioning
-- ...
```

## Troubleshooting

### Migration Failed

```bash
# Check error
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck \
  -f infrastructure/migrations/00X_problematic.sql

# Fix the migration file
nano infrastructure/migrations/00X_problematic.sql

# Reapply
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck \
  -f infrastructure/migrations/00X_problematic.sql
```

### Table Already Exists

**Problem**: Migration fails saying table already exists

**Solution**: Use `CREATE TABLE IF NOT EXISTS`

```sql
-- Instead of:
CREATE TABLE weather_observations (...)

-- Use:
CREATE TABLE IF NOT EXISTS weather_observations (...)
```

### Connection Refused

**Problem**: Can't connect to DuckDB

**Solution**:
```bash
# Start DuckDB container
docker-compose -f infrastructure/docker/docker-compose.yml up -d duckdb

# Wait for health check
docker ps | grep duckdb

# Retry migration
bash scripts/init-db.sh
```

## Migration Versioning Strategy

### Current Approach

- **Sequential numbering** (001, 002, 003, ...)
- **Idempotent operations** (safe to rerun)
- **Applied automatically** by init script

### Alternative Approaches (Future)

1. **Flyway** - Java-based migration tool
   - Version tracking in database
   - Hash checking for validation
   - Undo migrations (with Enterprise version)

2. **Liquibase** - XML/YAML migrations
   - Database-agnostic
   - Rollback support
   - Complex change sets

3. **Alembic** - Python migrations
   - Airflow-native (Python framework)
   - SQLAlchemy integration
   - Auto-generate migrations

## Example: Creating a New Migration

### Scenario: Add audit columns

```bash
# 1. Determine next number
ls infrastructure/migrations | sort | tail -1
# Output: 001_create_weather_observations.sql

# 2. Create migration file
touch infrastructure/migrations/002_add_audit_columns.sql

# 3. Write SQL (editor)
cat > infrastructure/migrations/002_add_audit_columns.sql << 'EOF'
-- Migration 002: Add audit columns for tracking data changes
-- Adds created_at and updated_at timestamps to track record lifecycle

ALTER TABLE weather_observations
ADD COLUMN IF NOT EXISTS created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;

-- Add index on created_at for range queries
CREATE INDEX IF NOT EXISTS idx_weather_created_at
ON weather_observations(created_at);
EOF

# 4. Test locally
bash scripts/init-db.sh

# 5. Verify
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck \
  -c "\d weather_observations"

# 6. Commit
git add infrastructure/migrations/002_add_audit_columns.sql
git commit -m "Add migration: add audit columns"
```

## References

- [DuckDB Documentation](https://duckdb.org/docs/)
- [PostgreSQL ALTER TABLE](https://www.postgresql.org/docs/current/sql-altertable.html)
- [Database Migration Best Practices](https://en.wikipedia.org/wiki/Schema_migration)
