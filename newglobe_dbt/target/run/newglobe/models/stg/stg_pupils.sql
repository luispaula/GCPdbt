

  create or replace view `newglobe-pipeline`.`stg`.`stg_pupils`
  OPTIONS()
  as 

WITH base AS (
  SELECT
    CAST(dt AS DATE)            AS BUSINESS_DATE,
    TRIM(pupilid)               AS PUPILID,
    CASE WHEN LOWER(TRIM(firstname))  = 'nan' OR TRIM(firstname)  = '' THEN NULL ELSE TRIM(firstname)  END   AS FIRSTNAME,
    CASE WHEN LOWER(TRIM(MIDDLENAME)) = 'nan' OR TRIM(MIDDLENAME) = '' THEN NULL ELSE TRIM(MIDDLENAME) END AS MIDDLENAME,
    CASE WHEN LOWER(TRIM(LASTNAME))   = 'nan' OR TRIM(LASTNAME)   = '' THEN NULL ELSE TRIM(LASTNAME)   END AS LASTNAME,
    TRIM(status)                AS STATUS,
    TRIM(REGEXP_EXTRACT(academyname, r'^[^-]+'))          AS ACADEMYNAME,
    TRIM(gradeid)               AS GRADEID,
    TRIM(gradename)             AS GRADENAME,
    NULLIF(TRIM(stream),'')     AS STREAM_RAW,
    _ingest_ts,
    _source_file,
    _batch_id
  FROM `newglobe-pipeline`.`raw`.`pupils_parquet_ext`
),

normalized AS (
  SELECT
    *,
    UPPER(TRIM(STREAM_RAW)) AS STREAM_NORM,
    INITCAP(
      REGEXP_REPLACE(
        REGEXP_REPLACE(TRIM(GRADENAME), '([A-Za-z])(\\d)', '\\1 \\2'),
        '\\s+',
        ' '
      )
    ) AS GRADE_NAME_NORM
  FROM base
),

final AS (
  SELECT
    BUSINESS_DATE,
    PUPILID,
    FIRSTNAME,
    MIDDLENAME,
    LASTNAME,
    STATUS,
    ACADEMYNAME,
    GRADEID,
    GRADE_NAME_NORM AS GRADE_NAME,
    STREAM_NORM     AS STREAM,
    _ingest_ts,
    _source_file,
    _batch_id
  FROM normalized
)

SELECT * EXCEPT(rn)
FROM (
  SELECT
    final.*,
    ROW_NUMBER() OVER (
      PARTITION BY PUPILID, BUSINESS_DATE
      ORDER BY _ingest_ts DESC
    ) AS rn
  FROM final
)
WHERE rn = 1;

