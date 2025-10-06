{{ config(materialized='table') }}

WITH s AS (
  SELECT DISTINCT
    GRADEID,
    GRADE_NAME,
    STREAM
  FROM {{ ref('stg_pupils') }}
  WHERE GRADEID IS NOT NULL OR GRADE_NAME IS NOT NULL
)

SELECT
  {{ dbt_utils.generate_surrogate_key(['GRADEID','GRADE_NAME','STREAM']) }} AS GRADE_KEY,  -- surrogate key
  GRADEID,
  GRADE_NAME,
  STREAM
FROM s