WITH job_postings AS(
    SELECT *
    FROM {{ ref('fct_job_postings') }}
),
skills AS (
    SELECT *
    FROM {{ ref('stg_job_skills') }}
)
SELECT
    job_id,
    skill_id, 
    skill_keyword
FROM job_postings    
INNER JOIN skills USING (job_id)