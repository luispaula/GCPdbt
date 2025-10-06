{{ config(materialized = 'view') }}

WITH BASE AS (
  SELECT
    COALESCE(
      SAFE.PARSE_DATE('%Y-%m-%d', NULLIF(TRIM(Date), '')),
      CAST(dt AS DATE)
    ) AS BUSINESS_DATE,
    TRIM(Date) AS DATE,
    TRIM(PupilID) AS PUPILID,
    TRIM(Attendance) AS ATTENDANCE,
    _ingest_ts,
    _source_file,
    _batch_id
  FROM {{ source('raw', 'attendance_parquet_ext') }}
),

NORMALIZED AS (
  SELECT
    *,
    UPPER(TRIM(ATTENDANCE)) AS ATTENDANCE_NORM
  FROM BASE
),

FINAL AS (
  SELECT
    BUSINESS_DATE,
    DATE,
    PUPILID,
    ATTENDANCE,
    ATTENDANCE_NORM,
    _ingest_ts,
    _source_file,
    _batch_id
  FROM NORMALIZED
)

SELECT
  * EXCEPT(rn)
FROM (
  SELECT
    FINAL.*,
    ROW_NUMBER() OVER (
      PARTITION BY PUPILID, BUSINESS_DATE
      ORDER BY _ingest_ts DESC
    ) AS rn
  FROM FINAL
)
WHERE rn = 1
