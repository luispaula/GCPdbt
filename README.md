# NewGlobe Data Pipeline

## Overview

End-to-end pipeline on **GCP** to build a **data mart** for analyzing **pupils**, and **attendance performance**.

* **Landing → Bronze (GCS):** CSV → Parquet (partitioned), idempotent loads, file registry
* **Raw (BigQuery External):** External tables over Bronze Parquet
* **Staging (dbt Views):** Clean, normalize, dedupe
* **Data Mart (dbt Tables):** Star schema (dimensions, enrollment bridge, attendance fact)
* **Orchestration:** Bash script scheduled via cron (local) or Airflow (Cloud Composer)
* **File Tracking:** `ops.file_registry` in BigQuery stores metadata (URI, hash, size, processed date)
* **File Movement:** After processing, files can optionally be moved to an "archive" folder in GCS to avoid reprocessing.

---

## Architecture

```mermaid
flowchart TD
  A[CSV files in GCS landing<br/>gs://<bucket>/<feed>/dt=YYYY-MM-DD/*.csv] --> B[Bronze Parquet<br/>gs://<bucket>/bronze/<feed>/dt=YYYY-MM-DD/*.parquet]
  B --> C[BigQuery External Tables<br/>raw.<feed>_parquet_ext]
  C --> D[dbt Staging (views)<br/>stg_pupils, stg_attendance]
  D --> E[Dimensions (tables)<br/>dim_academy, dim_grade, dim_class, dim_pupils, dim_date]
  E --> F[Bridge (table)<br/>bridge_enrollment]
  F --> G[Fact (table)<br/>fact_attendance]
```

---

## Orchestration



### Option A — Local Cron + Bash Script

Minimal script (`scripts/run_pipeline.sh`):

```bash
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
```

Cron job to run every day at 04:00:

```cron
0 4 * * * /bin/bash -lc '/Users/du/Desktop/newGlobeBC/scripts/run_pipeline.sh >> /Users/du/Desktop/newGlobeBC/logs/pipeline.log 2>&1'
```

### Option B — Cloud Composer (Airflow on GCP)

* Task 1: Bronze loader (PythonOperator)
* Task 2: dbt staging models
* Task 3: dbt dimensions + bridge
* Task 4: dbt fact
* Daily trigger with retries and monitoring in Composer UI --> NOT IMPLEMENTED 

### Option C — GitHub Actions (CI/CD)

--> NOT IMPLEMENTED 
```

Configured to:

* Run bronze loader
* Run dbt staging, dimensions, bridge, and fact

Secrets required:

* `GCP_PROJECT_ID`
* `LANDING_BUCKET`
* `GCP_SA_JSON`

---

## Notes

* **File Registry** prevents reprocessing of the same file (checked via `md5` + size).
* **Incremental Models:** Some dbt models (fact, bridge) can be run incrementally, but current setup uses full refresh for consistency.
* **Logs:** Pipeline logs are written to `logs/` folder for traceability.
* **Archival:** You can configure the bronze loader to move processed files to a dedicated archive folder in GCS.

---

