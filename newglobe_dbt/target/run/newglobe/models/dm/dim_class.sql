
  
    

    create or replace table `newglobe-pipeline`.`dm`.`dim_class`
      
    
    

    
    OPTIONS()
    as (
      

WITH src AS (
  SELECT DISTINCT
    ACADEMYNAME,
    GRADEID,
    GRADE_NAME,
    STREAM
  FROM `newglobe-pipeline`.`stg`.`stg_pupils`
  WHERE ACADEMYNAME IS NOT NULL
    AND (GRADEID IS NOT NULL OR GRADE_NAME IS NOT NULL)
)

SELECT
  to_hex(md5(cast(coalesce(cast(ACADEMYNAME as string), '_dbt_utils_surrogate_key_null_') || '-' || coalesce(cast(GRADEID as string), '_dbt_utils_surrogate_key_null_') || '-' || coalesce(cast(GRADE_NAME as string), '_dbt_utils_surrogate_key_null_') || '-' || coalesce(cast(STREAM as string), '_dbt_utils_surrogate_key_null_') as string))) AS CLASS_KEY,  -- surrogate key
*
FROM src
    );
  