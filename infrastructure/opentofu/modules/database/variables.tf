# ============================================================================
# Database Module Variables
# ============================================================================

variable "project_root" {
  description = "Path to project root directory"
  type        = string
}

variable "services_ready" {
  description = "Dependency on services being ready"
  type        = string
}
