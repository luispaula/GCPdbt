{{ config(materialized='table') }}

WITH src AS (
  SELECT DISTINCT
    ACADEMYNAME,
    GRADEID,
    GRADE_NAME,
    STREAM
  FROM {{ ref('stg_pupils') }}
  WHERE ACADEMYNAME IS NOT NULL
    AND (GRADEID IS NOT NULL OR GRADE_NAME IS NOT NULL)
)

SELECT
  {{ dbt_utils.generate_surrogate_key(['ACADEMYNAME','GRADEID','GRADE_NAME','STREAM']) }} AS CLASS_KEY,  -- surrogate key
*
FROM src