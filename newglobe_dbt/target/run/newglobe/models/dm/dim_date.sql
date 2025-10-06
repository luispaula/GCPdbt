
  
    

    create or replace table `newglobe-pipeline`.`dm`.`dim_date`
      
    
    

    
    OPTIONS()
    as (
      

with bounds as (
  select
    min(business_date) as start_date,
    max(business_date) as end_date
  from (
    select business_date from `newglobe-pipeline`.`stg`.`stg_pupils`
    union all
    select business_date from `newglobe-pipeline`.`stg`.`stg_attendance`
  )
),
calendar as (
  select
    d as DATE,
    extract(year      from d)                             as YEAR,
    extract(month     from d)                             as MONTH,
    format_date('%B', d)                                  as MONTH_NAME,
    extract(day       from d)                             as DAY,
    extract(isoweek   from d)                             as ISO_WEEK,
    extract(dayofweek from d)                             as DAY_OF_WEEK,
    format_date('%A', d)                                  as DAY_NAME,
   
  from bounds,
  unnest(generate_date_array(start_date, end_date)) as d
)

select
  cast(format_date('%Y%m%d', DATE) as int64)              as DATE_KEY,
  DATE,
  YEAR,
  MONTH,
  MONTH_NAME,
  DAY,
  ISO_WEEK,
  DAY_OF_WEEK,
  DAY_NAME,
  
from calendar
order by DATE
    );
  