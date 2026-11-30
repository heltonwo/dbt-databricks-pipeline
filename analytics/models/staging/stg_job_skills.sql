WITH source AS (
    SELECT *
    FROM {{ source('jobs', 'raw_job_skills') }}
    WHERE _rescued_data IS NULL
),

cleaned AS (
    SELECT
        job_id,
        skill_id,
        TRIM(skill_keyword) AS skill_keyword
    FROM source
    WHERE job_id IS NOT NULL
      AND skill_id IS NOT NULL
)

SELECT *
FROM cleaned 