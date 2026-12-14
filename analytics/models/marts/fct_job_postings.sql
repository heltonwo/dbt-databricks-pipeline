{{
    config(
        materialized='incremental',
        unique_key='job_id',
        incremental_strategy='merge'
    )
}}
WITH source_filtered AS (
    SELECT * FROM {{ ref('stg_job_postings') }}
    WHERE job_id IS NOT NULL
    {% if is_incremental() %}
      AND search_date >= (
          SELECT COALESCE(MAX(search_date), DATE '1900-01-01')
          FROM {{ this }}
      )
    {% endif %}
),
deduped AS ( 
    SELECT *,
    ROW_NUMBER() OVER(
                       PARTITION BY job_id 
                       ORDER BY search_date DESC, searched_at DESC
                       ) AS row_num
    FROM source_filtered
)
    SELECT
        job_id,
        job_title,
        search_term,
        company_name,
        job_location,
        source_platform,
        job_schedule_type,
        job_work_from_home,
        search_date,
        salary_min,
        salary_max,
        salary_avg,
        salary_period,
        salary_currency,
        has_health_insurance,
        has_dental_insurance,
        has_paid_time_off,
        has_no_degree_mentioned
    FROM deduped
    WHERE row_num = 1
