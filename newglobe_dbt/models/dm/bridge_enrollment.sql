-- models/dm/bridge_enrollment.sql
{{ config(
  materialized='incremental',
  unique_key=['PUPILID','CLASS_KEY','VALID_FROM'],
  on_schema_change='append_new_columns'
) }}

-- 1) base diária: apanha apenas a janela necessária quando incremental
WITH DAILY AS (
  SELECT
    P.BUSINESS_DATE,
    P.PUPILID,
    C.CLASS_KEY
  FROM {{ ref('stg_pupils') }} P
  JOIN {{ ref('dim_class') }} C
    ON UPPER(TRIM(P.ACADEMYNAME)) = UPPER(TRIM(C.ACADEMYNAME))
   AND UPPER(TRIM(P.GRADE_NAME )) = UPPER(TRIM(C.GRADE_NAME))
   AND UPPER(TRIM(P.STREAM     )) = UPPER(TRIM(C.STREAM))
  {% if is_incremental() %}
  WHERE P.BUSINESS_DATE >= (
    -- volta 14 dias antes do último VALID_FROM já carregado
    SELECT COALESCE(DATE_SUB(MAX(VALID_FROM), INTERVAL 14 DAY), DATE '1900-01-01')
    FROM {{ this }}
  )
  {% endif %}
),

-- 2) ordenar por aluno/dia e detetar mudança de turma
ORDERED AS (
  SELECT
    *,
    LAG(CLASS_KEY) OVER (PARTITION BY PUPILID ORDER BY BUSINESS_DATE) AS PREV_CLASS_KEY
  FROM DAILY
),

-- 3) abrir novo segmento quando a turma muda
GROUPED AS (
  SELECT
    *,
    CASE WHEN PREV_CLASS_KEY IS DISTINCT FROM CLASS_KEY THEN 1 ELSE 0 END AS CHANGE_FLAG,
    SUM(CASE WHEN PREV_CLASS_KEY IS DISTINCT FROM CLASS_KEY THEN 1 ELSE 0 END)
      OVER (PARTITION BY PUPILID ORDER BY BUSINESS_DATE
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)           AS SEGMENT_ID
  FROM ORDERED
),

-- 4) colapsar dias consecutivos na mesma turma em intervalos [from, to)
COLLAPSED AS (
  SELECT
    PUPILID,
    CLASS_KEY,
    MIN(BUSINESS_DATE) AS VALID_FROM
  FROM GROUPED
  GROUP BY PUPILID, CLASS_KEY, SEGMENT_ID
),

FINAL_SEGMENTS AS (
  SELECT
    PUPILID,
    CLASS_KEY,
    VALID_FROM,
    LEAD(VALID_FROM) OVER (PARTITION BY PUPILID ORDER BY VALID_FROM) AS NEXT_START
  FROM COLLAPSED
)

-- 5) saída (com IS_CURRENT)
SELECT
  PUPILID,
  CLASS_KEY,
  VALID_FROM,
  COALESCE(DATE_SUB(NEXT_START, INTERVAL 1 DAY), DATE '9999-12-31') AS VALID_TO,
  CAST(NEXT_START IS NULL AS INT64) AS IS_CURRENT
FROM FINAL_SEGMENTS