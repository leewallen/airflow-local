#!/bin/bash
#
# Deploy Script - Start and Configure Everything
# This script automates the complete setup of the Airflow local environment
#

set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
PROJECT_ROOT="$( cd "$SCRIPT_DIR/.." && pwd )"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Helper functions
print_header() {
    echo ""
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}========================================${NC}"
    echo ""
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

print_step() {
    echo ""
    echo -e "${BLUE}→ $1${NC}"
}

# Main deployment
main() {
    print_header "AIRFLOW LOCAL - FULL DEPLOYMENT"

    # Step 1: Check prerequisites
    print_step "Step 1: Checking prerequisites..."

    if ! command -v docker &> /dev/null; then
        print_error "Docker is not installed"
        echo "  Install from: https://www.docker.com/products/docker-desktop"
        exit 1
    fi
    print_success "Docker is installed"

    if ! docker compose version &> /dev/null; then
        print_error "Docker Compose is not installed"
        echo "  Docker Compose should be included with Docker Desktop"
        echo "  Reinstall Docker from: https://www.docker.com/products/docker-desktop"
        exit 1
    fi
    print_success "Docker Compose is installed"

    if ! command -v python3 &> /dev/null; then
        print_error "Python 3 is not installed"
        exit 1
    fi
    print_success "Python 3 is installed"

    # Step 2: Run bootstrap if needed
    print_step "Step 2: Setting up Python environment..."

    if [ ! -d "$PROJECT_ROOT/venv" ]; then
        echo "Virtual environment not found, running bootstrap..."
        bash "$SCRIPT_DIR/bootstrap.sh"
    else
        print_success "Virtual environment already exists"
    fi

    # Step 3: Check and create .env if needed
    print_step "Step 3: Checking environment configuration..."

    if [ ! -f "$PROJECT_ROOT/infrastructure/docker/.env" ]; then
        print_warning ".env file not found, creating from template..."
        cp "$PROJECT_ROOT/infrastructure/docker/.env.example" "$PROJECT_ROOT/infrastructure/docker/.env"
        print_warning "Please update .env with your values:"
        echo "  - AIRFLOW_UID: Run 'id -u' to get your user ID"
        echo "  - _AIRFLOW_WWW_USER_PASSWORD: Change the default password"
        echo "  - OPENWEATHER_API_KEY: Get from https://openweathermap.org/api"
        echo ""
        read -p "Press Enter when you've updated .env (or Ctrl+C to cancel)..."
    else
        print_success ".env file exists"
    fi

    # Step 4: Start Docker services
    print_step "Step 4: Starting Docker services..."

    DOCKER_DIR="$PROJECT_ROOT/infrastructure/docker"

    # Determine which docker compose command to use
    if command -v docker-compose &> /dev/null; then
        DOCKER_COMPOSE_CMD="docker-compose"
    elif docker compose version &> /dev/null; then
        DOCKER_COMPOSE_CMD="docker compose"
    else
        print_error "Neither 'docker-compose' nor 'docker compose' found"
        exit 1
    fi

    cd "$DOCKER_DIR"

    if $DOCKER_COMPOSE_CMD ps | grep -q "Up"; then
        print_warning "Some containers are already running"
        read -p "Do you want to restart them? (y/N) " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            echo "Restarting services..."
            $DOCKER_COMPOSE_CMD restart
        fi
    else
        echo "Starting containers..."
        $DOCKER_COMPOSE_CMD up -d
    fi

    # Wait for services to be healthy
    print_step "Step 5: Waiting for services to be healthy..."

    MAX_ATTEMPTS=60
    ATTEMPT=0

    while [ $ATTEMPT -lt $MAX_ATTEMPTS ]; do
        if $DOCKER_COMPOSE_CMD ps | grep -q "unhealthy\|Exited"; then
            echo "  Some services are unhealthy, waiting... ($ATTEMPT/$MAX_ATTEMPTS)"
            sleep 2
            ATTEMPT=$((ATTEMPT + 1))
        else
            break
        fi
    done

    # Check if all services are up
    if $DOCKER_COMPOSE_CMD ps | grep -q "unhealthy\|Exited"; then
        print_error "Some services failed to start"
        echo ""
        echo "Service status:"
        $DOCKER_COMPOSE_CMD ps
        exit 1
    fi

    print_success "All services are healthy"

    # Step 6: Initialize database
    print_step "Step 6: Initializing database..."

    cd "$PROJECT_ROOT"
    bash "$SCRIPT_DIR/init-db.sh" > /dev/null 2>&1 || {
        print_error "Database initialization failed"
        echo "Run: bash scripts/init-db.sh for more details"
        exit 1
    }

    print_success "Database initialized"

    # Step 7: Verify setup
    print_step "Step 7: Verifying setup..."

    VERIFY_RESULT=$(bash "$SCRIPT_DIR/verify-setup.sh" 2>&1 | tail -5)

    if echo "$VERIFY_RESULT" | grep -q "All checks passed"; then
        print_success "All checks passed!"
    else
        print_warning "Some checks failed. Run 'bash scripts/verify-setup.sh' for details"
    fi

    # Final summary
    print_header "DEPLOYMENT COMPLETE!"

    echo "Services are running:"
    $DOCKER_COMPOSE_CMD ps

    echo ""
    echo "Next steps:"
    echo ""
    echo "1. Access Airflow Web UI:"
    echo "   ${BLUE}http://localhost:8080${NC}"
    echo "   Username: airflow"
    echo "   Password: (from your .env file)"
    echo ""
    echo "2. Enable and run the weather DAG:"
    echo "   - Go to http://localhost:8080/dags/fetch_weather_data"
    echo "   - Click the toggle to enable the DAG"
    echo "   - Or trigger a manual run"
    echo ""
    echo "3. Query the data:"
    echo "   ${BLUE}PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck${NC}"
    echo "   SELECT COUNT(*) FROM weather_observations;"
    echo ""
    echo "4. View logs:"
    echo "   ${BLUE}docker compose -f infrastructure/docker/docker-compose.yml logs -f airflow-webserver${NC}"
    echo ""
    echo "5. Tear down everything:"
    echo "   ${BLUE}bash scripts/teardown.sh${NC}"
    echo ""

    print_success "Deployment successful!"
}

# Run main function
main "$@"
