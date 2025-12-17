# ============================================================================
# Docker Module - Docker Compose Infrastructure Management
# ============================================================================

terraform {
  required_version = ">= 1.0"
  required_providers {
    null = {
      source  = "hashicorp/null"
      version = "~> 3.2"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.4"
    }
  }
}

# ============================================================================
# Create .env File
# ============================================================================

resource "local_file" "env_file" {
  filename = "${var.docker_dir}/.env"

  content = join("\n", [
    for key, value in var.env_vars :
    "${key}=${value}"
  ])

  lifecycle {
    ignore_changes = [content]
  }
}

# ============================================================================
# Deploy Docker Compose Infrastructure
# ============================================================================

resource "null_resource" "docker_compose_up" {
  depends_on = [local_file.env_file]

  provisioner "local-exec" {
    working_dir = var.docker_dir
    command     = <<-EOT
      set -e
      sleep 2
      docker compose up -d
    EOT
  }

  triggers = {
    docker_compose = filemd5("${var.docker_dir}/docker-compose.yml")
    env_file       = local_file.env_file.id
  }
}

# ============================================================================
# Wait for Services to Be Healthy
# ============================================================================

resource "null_resource" "wait_for_services" {
  depends_on = [null_resource.docker_compose_up]

  provisioner "local-exec" {
    command = "sleep 30"
  }

  provisioner "local-exec" {
    command = <<-EOT
      set -e
      echo "Waiting for services to be healthy..."
      max_attempts=60
      attempt=0
      while [ $attempt -lt $max_attempts ]; do
        if docker compose -f ${var.docker_dir}/docker-compose.yml ps | grep -q "unhealthy\|Exited"; then
          echo "  Services still starting... ($attempt/$max_attempts)"
          sleep 2
          attempt=$((attempt + 1))
        else
          echo "  All services healthy!"
          break
        fi
      done
    EOT
  }
}

# ============================================================================
# Cleanup on Destroy
# ============================================================================

resource "null_resource" "docker_compose_down" {
  provisioner "local-exec" {
    when    = destroy
    command = "cd ../docker && docker compose down -v"
  }
}
