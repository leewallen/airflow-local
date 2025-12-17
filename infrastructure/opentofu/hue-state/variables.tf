variable "db_host" {
  description = "DuckDB host (via PostgreSQL protocol)"
  type        = string
}

variable "db_port" {
  description = "DuckDB port"
  type        = number
  default     = 5432
}

variable "db_name" {
  description = "DuckDB database name"
  type        = string
}

variable "db_user" {
  description = "DuckDB user"
  type        = string
}

variable "db_password" {
  description = "DuckDB password"
  type        = string
  sensitive   = true
}
