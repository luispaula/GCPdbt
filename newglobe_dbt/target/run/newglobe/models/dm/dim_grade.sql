
  
    

    create or replace table `newglobe-pipeline`.`dm`.`dim_grade`
      
    
    

    
    OPTIONS()
    as (
      

WITH s AS (
  SELECT DISTINCT
    GRADEID,
    GRADE_NAME,
    STREAM
  FROM `newglobe-pipeline`.`stg`.`stg_pupils`
  WHERE GRADEID IS NOT NULL OR GRADE_NAME IS NOT NULL
)

SELECT
  to_hex(md5(cast(coalesce(cast(GRADEID as string), '_dbt_utils_surrogate_key_null_') || '-' || coalesce(cast(GRADE_NAME as string), '_dbt_utils_surrogate_key_null_') || '-' || coalesce(cast(STREAM as string), '_dbt_utils_surrogate_key_null_') as string))) AS GRADE_KEY,  -- surrogate key
  GRADEID,
  GRADE_NAME,
  STREAM
FROM s
    );
  