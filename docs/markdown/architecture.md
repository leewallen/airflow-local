# Architecture Documentation

This document explains the architecture of the airflow-local project, including component relationships, data flow, and design decisions.

## System Architecture

### High-Level Overview

```
┌──────────────────────────────────────────────────────────┐
│                  User Interface Layer                     │
│  Airflow Web UI (http://localhost:8080)                  │
│  Browser-based DAG management & monitoring                │
└──────────────────┬───────────────────────────────────────┘
                   │
┌──────────────────────────────────────────────────────────┐
│            Orchestration Layer (Airflow 2.7.3)            │
├──────────────────────────────────────────────────────────┤
│  Webserver         │ Scheduler           │ Executor      │
│  (Port 8080)       │ (DAG scheduling)    │ (Task runs)   │
│                    │                     │               │
│  Manages UI &      │ Periodically        │ Executes      │
│  REST API          │ triggers DAGs       │ tasks via     │
│                    │                     │ Workers       │
└──────────────────┬────────────────────────┬──────────────┘
                   │                        │
        ┌──────────┴─────────┐    ┌────────┴─────────┐
        │                    │    │                  │
┌───────────────────┐ ┌──────────────────┐ ┌─────────────────────┐
│ Task Metadata     │ │ Message Broker   │ │ Worker Processes    │
│                   │ │                  │ │                     │
│ PostgreSQL 13     │ │ Redis 7.2        │ │ Celery Workers      │
│ (Port 5432)       │ │ (Port 6379)      │ │ Execute DAG tasks   │
│                   │ │                  │ │                     │
│ - DAG runs        │ │ - Task queue     │ │ - Data fetch        │
│ - Metrics         │ │ - Results store  │ │ - Transform         │
│ - Variables       │ │                  │ │ - Load to DuckDB    │
│ - Connections     │ │                  │ │                     │
└───────────────────┘ └──────────────────┘ └─────────────────────┘
        │
        └──────────┬──────────────────────────────────────┐
                   │                                      │
        ┌──────────────────────┐            ┌────────────────────┐
        │   Data Warehouse     │            │ External APIs      │
        │                      │            │                    │
        │ DuckDB (MyDuck)      │            │ OpenWeatherMap     │
        │ (Port 15432)         │            │ API                │
        │                      │            │                    │
        │ - weather_observations            │ - Weather data     │
        │ - analytics tables               │ - Real-time info   │
        │                                   │                    │
        └──────────────────────┘            └────────────────────┘
```

## Component Details

### 1. Airflow Components

#### Webserver
- **Purpose**: Provides web UI for DAG management
- **Port**: 8080
- **Responsibilities**:
  - Display DAG structure and status
  - Manage variables and connections
  - Monitor task execution
  - Provide REST API for programmatic access

#### Scheduler
- **Purpose**: Monitors DAGs and triggers scheduled tasks
- **Responsibilities**:
  - Parse DAG files every 60 seconds
  - Determine when DAGs should run based on schedule
  - Queue tasks to the message broker
  - Monitor task completion

#### CeleryExecutor with Workers
- **Purpose**: Distributes task execution across worker nodes
- **Components**:
  - `executor`: Coordination and task distribution
  - `worker`: Processes execute actual tasks
- **Responsibilities**:
  - Receive tasks from scheduler
  - Execute tasks in parallel
  - Return results to PostgreSQL metadata store

### 2. Message Broker (Redis)

- **Purpose**: Communication between scheduler and workers
- **Port**: 6379
- **Responsibilities**:
  - Task queue management
  - Result backend storage
  - Task status tracking

### 3. Metadata Store (PostgreSQL)

- **Purpose**: Central repository for Airflow state
- **Port**: 5432
- **Responsibilities**:
  - Store DAG definitions and metadata
  - Track task instance history
  - Store run state
  - Manage variables and connections
  - Store logs and metrics

### 4. Data Warehouse (DuckDB)

- **Purpose**: Persistent data storage for analytics
- **Port**: 15432 (external) / 5432 (internal)
- **Technology**: MyDuck Server (PostgreSQL-compatible wrapper around DuckDB)
- **Responsibilities**:
  - Store weather observations
  - Enable complex analytics
  - Provide fast query performance
  - Support long-term data retention

## Data Flow

### Example: Weather Data Pipeline

```
1. TRIGGER
   DAG scheduled at 0 */4 * * * (every 4 hours)

2. FETCH
   fetch_weather_data task (SimpleHttpOperator)
   ├─ Get Airflow Variable: openweather_api_key
   ├─ Get Airflow Connection: openweather_api
   ├─ Call OpenWeatherMap API
   └─ Return JSON response → XCom

3. TRANSFORM
   transform_weather_data task (PythonOperator)
   ├─ Retrieve JSON from XCom
   ├─ Flatten nested structure
   ├─ Convert data types
   ├─ Create INSERT statement
   └─ Store SQL → XCom

4. LOAD
   insert_weather_data task (PythonOperator)
   ├─ Retrieve SQL from XCom
   ├─ Get Airflow Connection: duckdb_connection
   ├─ Execute INSERT via PostgreSQL driver
   └─ Data now in DuckDB

5. VERIFY
   Query DuckDB:
   SELECT COUNT(*) FROM weather_observations
   WHERE created_at > NOW() - INTERVAL '4 hours'
```

## Configuration Flow

### Secrets Management

```
├─ .env file (gitignored)
│  └─ Contains: API keys, passwords, credentials
│
├─ Airflow Variables (PostgreSQL)
│  └─ Key: openweather_api_key
│     Value: (from .env via docker compose environment)
│
└─ Airflow Connections (PostgreSQL)
   ├─ openweather_api (HTTP)
   │  └─ Host, port from docker-compose
   └─ duckdb_connection (PostgreSQL)
      └─ Host, port, credentials for DuckDB
```

### Environment Variables

```
docker-compose.yml
    ↓
    OPENWEATHER_API_KEY (from .env)
    ↓
Airflow container environment
    ↓
airflow variables set openweather_api_key
    ↓
PostgreSQL variables table
    ↓
DAG retrieves via: Variable.get("openweather_api_key")
```

## Deployment Phases

### Phase 1: Local Development (Current)

```
Developer's Machine
├─ Docker Desktop
├─ docker-compose (orchestration)
├─ airflow-local (project)
└─ Local .env file
```

**Key characteristics**:
- All services run as Docker containers
- Shared Docker network for inter-service communication
- Volume mounts for code synchronization
- Single docker-compose.yml file

### Phase 2: Staging (K3s Cluster)

```
K3s Cluster
├─ Kubernetes namespaces
├─ Helm charts (package management)
├─ Persistent volumes (for data)
├─ ConfigMaps (configuration)
└─ Secrets (credentials)
```

**Key characteristics**:
- Distributed across multiple nodes
- Horizontal scaling capabilities
- Secrets managed by Kubernetes
- Helm for templating and versioning

### Phase 3: Production (K3s + GitOps)

```
K3s Cluster
├─ ArgoCD (GitOps controller)
├─ Git repository (single source of truth)
├─ Automated deployments
├─ High availability setup
└─ Monitoring & logging (Prometheus, ELK)
```

**Key characteristics**:
- Fully automated deployments
- Git-driven infrastructure
- Audit trail via git history
- Infrastructure as Code

## File Organization

### DAG Organization

```
dags/
└─ example_01/
   ├─ __init__.py          # Package marker
   ├── weather_dag.py      # DAG definition
   └─ README.md            # DAG documentation
```

**Design decision**: Each example/project gets its own subdirectory for clarity and future scalability.

### Database Migrations

```
infrastructure/migrations/
├─ 001_create_weather_observations.sql
├─ 002_create_indexes.sql
└─ 003_add_audit_columns.sql
```

**Design decision**: Versioned, sequential migrations ensure consistent schema deployment across environments.

### Infrastructure as Code

```
infrastructure/
├─ docker/              # Local development config
├─ k3s/                # Kubernetes deployment
│  ├─ helm/           # Helm chart approach
│  └─ kustomize/      # Kustomize approach
└─ opentofu/          # Cluster infrastructure
```

**Design decision**: Separate concerns by deployment target and tool.

### Tests

```
tests/
├─ unit/
│  └─ dags/test_weather_dag.py      # Unit tests for DAG logic
└─ integration/
   └─ dags/test_weather_dag_integration.py  # Full pipeline tests
```

**Design decision**: Mirror source structure for easy navigation.

## Technology Decisions

### Why DuckDB?

| Aspect | Benefit |
|--------|---------|
| PostgreSQL compatible | Easy integration with Airflow |
| Embedded database | No separate database server needed locally |
| OLAP focused | Excellent for analytical queries |
| Fast in-process | Good performance for data volumes |

### Why OpenTofu?

| Aspect | Benefit |
|--------|---------|
| Open source | No vendor lock-in |
| HCL syntax | Similar to Terraform (easier for teams) |
| Infrastructure focus | Designed for infrastructure, not apps |
| Modular | Supports code reuse via modules |

### Why CeleryExecutor?

| Aspect | Benefit |
|--------|---------|
| Distributed | Scales across multiple machines |
| Industry standard | Well-documented, widely used |
| Flexible | Can use different brokers/backends |
| Reliable | Persistent task queue, retry logic |

## Security Architecture

### Secret Management

```
┌─────────────────────────────────────────┐
│ Airflow Variables (PostgreSQL)          │
│ - Marked as sensitive                   │
│ - Not shown in logs/UI                  │
│ - Example: openweather_api_key          │
└─────────────────────────────────────────┘
```

### Network Isolation

```
Docker Network: "airflow-local"
├─ Internal communication via service names
├─ No exposure to host network (except ports)
├─ Environment-based credentials
└─ .gitignore protects .env files
```

## Scalability Considerations

### Current Limits (Docker Compose)

- Single machine deployment
- All services on one host
- Limited to machine resources
- Good for development/testing

### K3s Deployment Benefits

- Distributed across nodes
- Horizontal pod autoscaling
- Service mesh capabilities
- Load balancing
- Persistent volume management

## Monitoring & Logging

### Airflow Built-in Monitoring

- Airflow web UI shows:
  - DAG run history
  - Task success/failure rates
  - Task execution times
  - Resource usage per worker

### Logging

- Logs stored in PostgreSQL
- Available via Airflow UI
- File-based logs in mounted volumes
- Configurable via logging.cfg

### Future Enhancements

- Prometheus for metrics
- ELK stack for centralized logging
- Grafana for dashboards
- Alerts via email/Slack

## Data Retention

### Metadata (PostgreSQL)

- Stored indefinitely
- No automatic cleanup
- Can be archived/purged manually

### Airflow Logs

- Stored in volumes
- Retention: 30 days (configurable)
- Can be exported to cloud storage

### Data (DuckDB)

- Stored in persistent volume
- No automatic cleanup
- Query and analyze as needed

## References

- [Airflow Architecture](https://airflow.apache.org/docs/apache-airflow/stable/concepts/overview.html)
- [DuckDB Architecture](https://duckdb.org/docs/architecture/overview.html)
- [Kubernetes Architecture](https://kubernetes.io/docs/concepts/architecture/)
