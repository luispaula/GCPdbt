
  
    

    create or replace table `newglobe-pipeline`.`dm`.`dim_academy`
      
    
    

    
    OPTIONS()
    as (
      

WITH s AS (
  SELECT DISTINCT
    ACADEMYNAME
  FROM `newglobe-pipeline`.`stg`.`stg_pupils`
  WHERE ACADEMYNAME IS NOT NULL
)

SELECT
  to_hex(md5(cast(coalesce(cast(ACADEMYNAME as string), '_dbt_utils_surrogate_key_null_') as string))) AS ACADEMY_KEY,
  ACADEMYNAME                                  
FROM s
    );
  