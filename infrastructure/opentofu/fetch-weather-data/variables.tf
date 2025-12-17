variable "db_host" {
  description = "DuckDB (MyDuck Server) host address"
  type        = string
  default     = "duckdb"
}

variable "db_port" {
  description = "DuckDB PostgreSQL protocol port"
  type        = number
  default     = 5432
}

variable "db_name" {
  description = "DuckDB database name"
  type        = string
  default     = "myduck"
}

variable "db_user" {
  description = "DuckDB database user"
  type        = string
  default     = "postgres"
}

variable "db_password" {
  description = "DuckDB database password"
  type        = string
  sensitive   = true
  default     = "duckdb"
}
