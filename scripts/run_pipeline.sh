#!/bin/bash
set -euo pipefail


PYTHON_SCRIPT="staging_job/python/bronze_from_csv.py"
DBT_DIR="newglobe_dbt"


OUTPUT=$(uv run --env-file .env python "$PYTHON_SCRIPT")

echo "$OUTPUT"


if echo "$OUTPUT" | grep -q "\[OK\] wrote"; then
  echo "[INFO] Files processed. Running dbt..."
  cd "$DBT_DIR"
  uv run dbt run --profiles-dir . 
else
  echo "[INFO] No new files processed. Skipping dbt run."
fi