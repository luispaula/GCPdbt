{{ config(materialized='table') }}

WITH s AS (
  SELECT DISTINCT
    ACADEMYNAME
  FROM {{ ref('stg_pupils') }}
  WHERE ACADEMYNAME IS NOT NULL
)

SELECT
  {{ dbt_utils.generate_surrogate_key(['ACADEMYNAME']) }} AS ACADEMY_KEY,
  ACADEMYNAME                                  
FROM s