# Infrastructure

This directory contains all infrastructure and deployment code for the airflow-local project.

## Directory Structure

```
infrastructure/
├── docker/                      # Local development with Docker Compose
│   ├── docker-compose.yml       # Main compose configuration
│   ├── .env.example             # Environment template
│   └── README.md                # Docker setup guide
│
├── migrations/                  # Database schema migrations
│   ├── 001_create_weather_observations.sql
│   ├── 002_create_indexes.sql   # (if added)
│   └── README.md                # Migration guide
│
├── k3s/                         # Kubernetes/K3s deployment
│   ├── helm/                    # Helm chart configuration
│   │   ├── Chart.yaml
│   │   ├── values.yaml
│   │   ├── values-dev.yaml
│   │   └── values-prod.yaml
│   └── kustomize/               # Kustomize templating
│       ├── base/
│       └── overlays/
│           ├── development/
│           └── production/
│
├── opentofu/                    # Infrastructure as Code
│   ├── versions.tf              # Provider configuration
│   ├── variables.tf             # Variable definitions
│   ├── outputs.tf               # Output values
│   ├── main.tf                  # Main configuration
│   ├── terraform.tfvars.example # Example variables
│   └── modules/                 # Reusable modules
│       ├── k3s_cluster/
│       └── airflow_deployment/
│
└── README.md                    # This file
```

## Quick Start

### Local Development (Docker Compose)

```bash
# Start services
cd docker
docker compose up -d

# Initialize database
bash ../../scripts/init-db.sh

# Verify setup
bash ../../scripts/verify-setup.sh
```

Access at: http://localhost:8080

### Production Deployment (K3s)

```bash
# See K3s deployment guide
cd k3s
cat README.md
```

## Environment Phases

### Phase 1: Local Development

**Technology**: Docker Compose
**Location**: `docker/` directory
**Purpose**: Development and testing
**Deployment**: `docker compose up -d`

Features:
- All services in containers
- Shared Docker network
- Volume mounts for code
- Single configuration file

### Phase 2: Staging (K3s)

**Technology**: Kubernetes with Helm/Kustomize
**Location**: `k3s/` directory
**Purpose**: Pre-production environment
**Deployment**: Helm or Kustomize

Features:
- Distributed across nodes
- Persistent volumes
- Secrets management
- ConfigMaps for configuration

### Phase 3: Production (K3s + GitOps)

**Technology**: K3s with ArgoCD
**Location**: Git repository
**Purpose**: Production environment
**Deployment**: Automated via GitOps

Features:
- Git-driven infrastructure
- Automated deployments
- Audit trail
- Monitoring and logging

## Components

### Docker (`docker/`)

Local development environment using Docker Compose.

**Key Files**:
- `docker-compose.yml` - Service definitions
- `.env.example` - Environment template

**Services**:
- Airflow (webserver, scheduler, workers)
- PostgreSQL (metadata store)
- Redis (message broker)
- DuckDB (data warehouse)

**Get Started**: See `docker/README.md`

### Database Migrations (`migrations/`)

Versioned SQL migration files for schema management.

**Features**:
- Sequential numbering (001, 002, 003...)
- Idempotent SQL (safe to rerun)
- Automatic application via init script

**Get Started**: See `migrations/README.md`

### Kubernetes (`k3s/`)

Kubernetes/K3s deployment configuration.

**Approaches**:
- **Helm**: Package manager for Kubernetes
- **Kustomize**: Template engine built into kubectl

**Overlays**:
- `development/` - Development environment
- `production/` - Production environment

**Get Started**: See `k3s/README.md` (coming soon)

### Infrastructure as Code (`opentofu/`)

OpenTofu configuration for cluster infrastructure.

**Purpose**: Automate K3s cluster provisioning

**Modules**:
- `k3s_cluster/` - Cluster setup
- `airflow_deployment/` - Airflow on K3s

**Get Started**: See `opentofu/README.md` (coming soon)

## Deployment Flow

```
Development (Local)
        ↓
docker compose up -d
        ↓
Services running on localhost:8080
        ↓
Commit code changes
        ↓
Staging (K3s Cluster)
        ↓
kubectl apply -k kustomize/overlays/development
or
helm install airflow helm/
        ↓
Services in K3s cluster
        ↓
Run integration tests
        ↓
Production (K3s + GitOps)
        ↓
Git push triggers ArgoCD
        ↓
Automatic deployment to production
```

## Common Tasks

### Start Local Development

```bash
cd docker
docker compose up -d
bash ../../scripts/init-db.sh
```

### Initialize Database

```bash
bash ../scripts/init-db.sh
```

### Add Database Migration

```bash
# Create migration file
touch migrations/00X_description.sql

# Write SQL (see migrations/README.md for examples)
nano migrations/00X_description.sql

# Apply locally
bash ../scripts/init-db.sh

# Commit changes
git add migrations/00X_description.sql
git commit -m "Add migration: description"
```

### Deploy to K3s

```bash
# Using Kustomize
kubectl apply -k k3s/kustomize/overlays/development

# Using Helm
helm install airflow k3s/helm/ -f k3s/helm/values-dev.yaml
```

### View Configuration

```bash
# Docker Compose
cat docker/docker-compose.yml

# K3s/Helm
cat k3s/helm/values.yaml

# K3s/Kustomize
cat k3s/kustomize/base/kustomization.yaml

# OpenTofu
cat opentofu/main.tf
```

## Environment Variables

### Docker Compose (.env)

```bash
AIRFLOW_UID=501                               # Your user ID
_AIRFLOW_WWW_USER_USERNAME=airflow            # Web username
_AIRFLOW_WWW_USER_PASSWORD=airflow            # Web password
OPENWEATHER_API_KEY=your-api-key              # API key
_PIP_ADDITIONAL_REQUIREMENTS=duckdb           # Additional packages
```

### K3s Secrets

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: airflow-secrets
type: Opaque
stringData:
  openweather-api-key: your-api-key
  duckdb-password: duckdb
```

### OpenTofu Variables

```hcl
variable "openweather_api_key" {
  description = "OpenWeatherMap API key"
  type        = string
  sensitive   = true
}
```

## Best Practices

### 1. Secrets Management

- ✅ Use `.env` files (gitignored) for local development
- ✅ Use Kubernetes Secrets for K3s
- ✅ Use OpenTofu sensitive variables for IaC
- ❌ Never commit API keys or passwords

### 2. Infrastructure as Code

- ✅ Version control all infrastructure code
- ✅ Use idempotent operations
- ✅ Document terraform/opentofu modules
- ❌ Never make manual infrastructure changes

### 3. Database Migrations

- ✅ Use sequential numbering
- ✅ Write idempotent SQL
- ✅ Test migrations locally first
- ✅ Document schema changes
- ❌ Never modify existing migration files

### 4. Configuration Management

- ✅ Use environment-specific overlays (dev, prod)
- ✅ Store defaults in version control
- ✅ Override with secrets/env vars
- ❌ Never hardcode environment-specific values

## Troubleshooting

### Docker Issues

```bash
# Check if Docker is running
docker ps

# Check container logs
docker compose -f docker/docker-compose.yml logs service-name

# Restart services
docker compose -f docker/docker-compose.yml restart
```

### Database Issues

```bash
# Connect to DuckDB
PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck

# Check migrations applied
SELECT * FROM information_schema.tables WHERE table_name='weather_observations';

# Reapply migrations
bash ../scripts/init-db.sh
```

### K3s Issues

```bash
# Check cluster status
kubectl cluster-info

# Check pod status
kubectl -n airflow get pods

# View pod logs
kubectl -n airflow logs deployment/airflow-webserver

# Describe pod for events
kubectl -n airflow describe pod <pod-name>
```

## Next Steps

1. **For local development**: See `docker/README.md`
2. **For database setup**: See `migrations/README.md`
3. **For K3s deployment**: See `k3s/README.md` (coming soon)
4. **For IaC**: See `opentofu/README.md` (coming soon)
5. **For complete guide**: See `../docs/local-setup.md`

## References

- [Docker Compose Documentation](https://docs.docker.com/compose/)
- [Kubernetes Documentation](https://kubernetes.io/docs/)
- [Helm Documentation](https://helm.sh/)
- [Kustomize Documentation](https://kustomize.io/)
- [OpenTofu Documentation](https://opentofu.org/)
