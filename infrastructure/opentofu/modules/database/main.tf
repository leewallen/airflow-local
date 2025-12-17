# ============================================================================
# Database Module - Database Initialization
# ============================================================================

terraform {
  required_version = ">= 1.0"
  required_providers {
    null = {
      source  = "hashicorp/null"
      version = "~> 3.2"
    }
  }
}

# ============================================================================
# Initialize Database
# ============================================================================

resource "null_resource" "init_database" {
  provisioner "local-exec" {
    command = "bash ${var.project_root}/scripts/init-db.sh"
  }

  triggers = {
    services_ready = var.services_ready
    migrations_weather = filemd5("${var.project_root}/infrastructure/migrations/001_create_weather_observations.sql")
    migrations_hue_state = filemd5("${var.project_root}/infrastructure/migrations/002_create_hue_state_observations.sql")
  }
}
