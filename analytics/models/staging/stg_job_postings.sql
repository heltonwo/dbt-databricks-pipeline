WITH source AS(
SELECT * 
FROM {{ source('jobs', 'raw_job_postings') }}
WHERE error IS NOT true
),
cleaned AS(
    SELECT
        job_id,
        job_title,
        TRIM(company_name) AS company_name,
        job_location,
        TRIM(REGEXP_REPLACE(job_via,'^via', '')) AS platform,
        job_posted_at,   
        job_salary,
        job_schedule_type,
        job_work_from_home,
        job_extensions_raw ,
        search_time AS search_at,
        search_date,
        search_term,
        search_location
    FROM source
)
SELECT *
FROM cleaned