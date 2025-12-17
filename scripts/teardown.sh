#!/bin/bash
#
# Teardown Script - Stop and Remove All Services and Data
# This script removes everything created during deployment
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

confirm() {
    local prompt="$1"
    local response
    read -p "$(echo -e ${YELLOW}$prompt${NC}) (y/N) " -n 1 -r
    echo
    [[ $REPLY =~ ^[Yy]$ ]]
}

# Main teardown
main() {
    print_header "AIRFLOW LOCAL - TEARDOWN"

    echo "This will remove:"
    echo "  - All running Docker containers"
    echo "  - All volumes (including data!)"
    echo "  - All temporary files"
    echo ""

    if ! confirm "Are you sure you want to continue?"; then
        echo "Teardown cancelled."
        exit 0
    fi

    # Step 1: Stop and remove Docker services
    print_step "Step 1: Stopping and removing Docker services..."

    DOCKER_DIR="$PROJECT_ROOT/infrastructure/docker"
    DOCKER_COMPOSE_FILE="$DOCKER_DIR/docker-compose.yml"

    if [ ! -f "$DOCKER_COMPOSE_FILE" ]; then
        print_error "docker-compose.yml not found at $DOCKER_COMPOSE_FILE"
        exit 1
    fi

    # Determine which docker compose command to use
    if command -v docker-compose &> /dev/null; then
        DOCKER_COMPOSE_CMD="docker-compose -f $DOCKER_COMPOSE_FILE"
    elif docker compose version &> /dev/null; then
        DOCKER_COMPOSE_CMD="docker compose -f $DOCKER_COMPOSE_FILE"
    else
        print_error "Neither 'docker-compose' nor 'docker compose' found"
        exit 1
    fi

    # Check for running containers
    RUNNING_COUNT=$($DOCKER_COMPOSE_CMD ps 2>/dev/null | grep -c " Up " || echo "0")

    if [ "$RUNNING_COUNT" -gt 0 ]; then
        echo "Found $RUNNING_COUNT running container(s)"
        echo "Stopping and removing containers..."

        if confirm "Remove volumes? (This deletes all data!)"; then
            $DOCKER_COMPOSE_CMD down -v
            if [ $? -eq 0 ]; then
                print_success "Containers and volumes removed"
            else
                print_error "Failed to remove containers and volumes"
                exit 1
            fi
        else
            $DOCKER_COMPOSE_CMD down
            if [ $? -eq 0 ]; then
                print_success "Containers removed (volumes kept)"
            else
                print_error "Failed to remove containers"
                exit 1
            fi
        fi
    else
        echo "Removing all containers (no running containers found)..."
        $DOCKER_COMPOSE_CMD down 2>/dev/null || true
        print_success "Docker services cleaned up"
    fi

    # Step 2: Destroy OpenTofu infrastructure (if applicable)
    print_step "Step 2: Cleaning up OpenTofu infrastructure..."

    OPENTOFU_DIR="$PROJECT_ROOT/infrastructure/opentofu"
    EXAMPLE_DIR="$OPENTOFU_DIR/fetch-weather-data"
    DAG_DEPLOY_DIR="$EXAMPLE_DIR/dag-deployment"

    # Check if OpenTofu has been initialized
    if [ -d "$EXAMPLE_DIR/.terraform" ] || [ -f "$EXAMPLE_DIR/terraform.tfstate" ]; then
        if confirm "Destroy OpenTofu infrastructure (fetch-weather-data)?"; then
            echo "Destroying fetch-weather-data infrastructure..."
            cd "$EXAMPLE_DIR"
            if command -v tofu &> /dev/null; then
                tofu destroy -auto-approve
                if [ $? -eq 0 ]; then
                    print_success "fetch-weather-data infrastructure destroyed"
                else
                    print_error "tofu destroy failed"
                    exit 1
                fi
            else
                print_error "tofu command not found in PATH"
                echo "Install OpenTofu: https://opentofu.org/docs/intro/install/"
                exit 1
            fi
        fi
    fi

    # Check dag-deployment
    if [ -d "$DAG_DEPLOY_DIR/.terraform" ] || [ -f "$DAG_DEPLOY_DIR/terraform.tfstate" ]; then
        if confirm "Destroy OpenTofu DAG deployment infrastructure?"; then
            echo "Destroying dag-deployment infrastructure..."
            cd "$DAG_DEPLOY_DIR"
            if command -v tofu &> /dev/null; then
                tofu destroy -auto-approve
                if [ $? -eq 0 ]; then
                    print_success "DAG deployment infrastructure destroyed"
                else
                    print_error "tofu destroy failed"
                    exit 1
                fi
            else
                print_error "tofu command not found in PATH"
                exit 1
            fi
        fi
    fi

    # Step 3: Clean up temporary files
    print_step "Step 3: Cleaning up temporary files..."

    cd "$PROJECT_ROOT"

    # Remove OpenTofu generated files
    rm -f infrastructure/opentofu/fetch-weather-data/.dag-config.env
    rm -f infrastructure/opentofu/fetch-weather-data/dag-deployment/.dag-config.env
    print_success "Removed OpenTofu temporary files"

    # Remove OpenTofu state and cache
    rm -rf infrastructure/opentofu/fetch-weather-data/.terraform
    rm -f infrastructure/opentofu/fetch-weather-data/terraform.tfstate*
    rm -rf infrastructure/opentofu/fetch-weather-data/dag-deployment/.terraform
    rm -f infrastructure/opentofu/fetch-weather-data/dag-deployment/terraform.tfstate*
    print_success "Removed OpenTofu state files"

    # Remove Python cache
    find . -type d -name __pycache__ -exec rm -rf {} + 2>/dev/null || true
    find . -type f -name "*.pyc" -delete 2>/dev/null || true
    print_success "Removed Python cache files"

    # Remove pytest cache
    rm -rf .pytest_cache 2>/dev/null || true
    print_success "Removed pytest cache"

    # Step 4: Optional - Remove virtual environment
    print_step "Step 4: Virtual environment cleanup..."

    if [ -d "$PROJECT_ROOT/venv" ]; then
        if confirm "Remove Python virtual environment?"; then
            echo "Removing virtual environment..."
            rm -rf "$PROJECT_ROOT/venv"
            print_success "Virtual environment removed"
        else
            print_warning "Virtual environment kept (can be removed manually with: rm -rf venv)"
        fi
    fi

    # Step 5: Optional - Reset .env
    print_step "Step 5: Environment configuration cleanup..."

    if [ -f "$PROJECT_ROOT/infrastructure/docker/.env" ]; then
        if confirm "Reset .env file to template?"; then
            echo "Resetting .env..."
            cp "$PROJECT_ROOT/infrastructure/docker/.env.example" "$PROJECT_ROOT/infrastructure/docker/.env"
            print_success ".env reset to template"
        else
            print_warning ".env file kept (contains sensitive data)"
        fi
    fi

    # Final summary
    print_header "TEARDOWN COMPLETE!"

    echo "Cleanup summary:"
    echo "  ✓ Docker containers removed"
    echo "  ✓ OpenTofu infrastructure destroyed"
    echo "  ✓ Temporary files cleaned"
    echo ""

    echo "Remaining resources (optional cleanup):"
    echo ""

    # Show remaining Docker images
    IMAGES=$(docker images 2>/dev/null | grep -E "airflow|postgres|redis|duckdb" | wc -l)
    if [ "$IMAGES" -gt 1 ]; then
        echo "Docker images (can be removed with 'docker rmi <image_id>'):"
        docker images 2>/dev/null | grep -E "airflow|postgres|redis|duckdb" | tail -n +2 || true
    else
        echo "Docker images: (none)"
    fi
    echo ""

    # Show remaining Docker volumes
    VOLUMES=$(docker volume ls 2>/dev/null | grep -E "docker_" | wc -l)
    if [ "$VOLUMES" -gt 1 ]; then
        echo "Docker volumes (can be removed with 'docker volume rm <volume_name>'):"
        docker volume ls 2>/dev/null | grep -E "docker_" | tail -n +2 || true
    else
        echo "Docker volumes: (none)"
    fi
    echo ""

    echo "To completely reset and start fresh:"
    echo "  1. Remove all Docker images: ${BLUE}docker system prune -a${NC}"
    echo "  2. Remove all volumes: ${BLUE}docker volume prune${NC}"
    echo "  3. Remove all virtual environments: ${BLUE}rm -rf venv${NC}"
    echo "  4. Run deploy again: ${BLUE}bash scripts/deploy.sh${NC}"
    echo ""

    print_success "Teardown successful!"
    echo "Your source code is preserved. Run 'bash scripts/deploy.sh' to start again."
}

# Run main function
main "$@"
