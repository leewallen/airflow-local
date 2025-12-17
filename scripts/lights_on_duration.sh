#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$SCRIPT_DIR"

cd "$ROOT_DIR"

PGPASSWORD=duckdb psql -h localhost -p 15432 -U postgres -d myduck -f light_on_time_per_day.sql
