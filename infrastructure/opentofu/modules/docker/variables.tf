# ============================================================================
# Docker Module Variables
# ============================================================================

variable "docker_dir" {
  description = "Path to docker directory containing docker-compose.yml"
  type        = string
}

variable "project_root" {
  description = "Path to project root directory"
  type        = string
}

variable "env_vars" {
  description = "Environment variables to write to .env file"
  type        = map(string)
  sensitive   = true
}
