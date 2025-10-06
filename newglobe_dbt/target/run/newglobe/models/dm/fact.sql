
  
    

    create or replace table `newglobe-pipeline`.`dm`.`fact`
      
    partition by business_date
    cluster by PUPIL_KEY, CLASS_KEY

    
    OPTIONS()
    as (
      

WITH ATT AS (
  SELECT
    BUSINESS_DATE,
    TRIM(PUPILID)             AS PUPILID,
    UPPER(TRIM(ATTENDANCE))   AS ATTENDANCE,
    _ingest_ts, _source_file, _batch_id
  FROM `newglobe-pipeline`.`stg`.`stg_attendance`
),

ENR AS (
  SELECT PUPILID, CLASS_KEY, VALID_FROM, VALID_TO
  FROM `newglobe-pipeline`.`dm`.`bridge_enrollment`
),

CLS AS (
  SELECT
    CLASS_KEY,
    ACADEMYNAME,
    GRADEID,
    GRADE_NAME,
    STREAM
  FROM `newglobe-pipeline`.`dm`.`dim_class`
),

ACA AS (
  SELECT
    ACADEMY_KEY,
    ACADEMYNAME
  FROM `newglobe-pipeline`.`dm`.`dim_academy`
),

GRD AS (
  SELECT
    GRADE_KEY,
    GRADEID,
    GRADE_NAME, 
    STREAM
  FROM `newglobe-pipeline`.`dm`.`dim_grade`
),

PUP AS (
  SELECT
    PUPILID,
    PUPIL_KEY
  FROM `newglobe-pipeline`.`dm`.`dim_pupils`
),

DTE AS (
  SELECT
    DATE      AS DATE_DIM,     -- <- a tua dim_date tem coluna DATE (não CAL_DATE)
    DATE_KEY
  FROM `newglobe-pipeline`.`dm`.`dim_date`
),

JOINED AS (
  SELECT
    A.BUSINESS_DATE,
    D.DATE_KEY,
    P.PUPIL_KEY,
    E.CLASS_KEY,
    AC.ACADEMY_KEY,
    G.GRADE_KEY,
    A.ATTENDANCE,
    CASE WHEN A.ATTENDANCE = 'PRESENT' THEN 1 ELSE 0 END AS IS_PRESENT,
    1 AS DAY_COUNT,

   
  FROM ATT A
  LEFT JOIN ENR E
    ON A.PUPILID = E.PUPILID
   AND A.BUSINESS_DATE BETWEEN E.VALID_FROM AND E.VALID_TO
  LEFT JOIN CLS C
    ON E.CLASS_KEY = C.CLASS_KEY
  LEFT JOIN ACA AC
    ON UPPER(TRIM(C.ACADEMYNAME)) = UPPER(TRIM(AC.ACADEMYNAME))
  LEFT JOIN GRD G
    ON UPPER(TRIM(C.GRADEID))     = UPPER(TRIM(G.GRADEID)) AND  
       UPPER(TRIM(C.STREAM))      = UPPER(TRIM(G.STREAM))
  LEFT JOIN PUP P
    ON A.PUPILID = P.PUPILID
  LEFT JOIN DTE D
    ON A.BUSINESS_DATE = D.DATE_DIM
)

SELECT
 *
FROM JOINED
    );
  