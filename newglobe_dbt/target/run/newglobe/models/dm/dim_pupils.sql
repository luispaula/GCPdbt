
  
    

    create or replace table `newglobe-pipeline`.`dm`.`dim_pupils`
      
    
    

    
    OPTIONS()
    as (
      

WITH S AS (
  SELECT
    BUSINESS_DATE,
    PUPILID,
    TRIM(FIRSTNAME)   AS FIRSTNAME,
    TRIM(MIDDLENAME)  AS MIDDLENAME,
    TRIM(LASTNAME)    AS LASTNAME,
    TRIM(ACADEMYNAME) AS ACADEMYNAME,
    _ingest_ts
  FROM `newglobe-pipeline`.`stg`.`stg_pupils`
),

RANKED AS (
  SELECT
    S.*,
    MIN(BUSINESS_DATE) OVER (PARTITION BY PUPILID) AS FIRST_SEEN_DATE,
    MAX(BUSINESS_DATE) OVER (PARTITION BY PUPILID) AS LAST_SEEN_DATE,
    ROW_NUMBER() OVER (
      PARTITION BY PUPILID
      ORDER BY BUSINESS_DATE DESC, _ingest_ts DESC
    ) AS RN
  FROM S
),

LATEST AS (
  SELECT
    BUSINESS_DATE,
    PUPILID,
    FIRSTNAME,
    MIDDLENAME,
    LASTNAME,
    ACADEMYNAME,
    FIRST_SEEN_DATE,
    LAST_SEEN_DATE
  FROM RANKED
  WHERE RN = 1
)

SELECT
  to_hex(md5(cast(coalesce(cast(PUPILID as string), '_dbt_utils_surrogate_key_null_') as string))) AS PUPIL_KEY,
  PUPILID,
  TRIM(
    CONCAT(
      IFNULL(FIRSTNAME, ''),
      IF(MIDDLENAME IS NULL, '', CONCAT(' ', MIDDLENAME)),
      IF(LASTNAME   IS NULL, '', CONCAT(' ', LASTNAME))
    )
  ) AS FULL_NAME,
  ACADEMYNAME,
  FIRST_SEEN_DATE,
  LAST_SEEN_DATE
FROM LATEST
    );
  