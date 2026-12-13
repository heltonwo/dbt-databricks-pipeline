WITH job_postings AS (
    SELECT * FROM {{ ref('fct_job_postings')}}
    --added a filter to allow for filtering by job title if the variable is set
    {% if var("job_title", none) %}
    WHERE search_term = '{{ var("job_title") }}'
    {% endif %}    
),
bsk AS(  
    SELECT * FROM {{ ref('bridge_job_skills')}}
),
dim_sk AS( 
    SELECT *  FROM {{ ref('dim_skill') }}
)
SELECT  
        display_name AS skill_name, 
        category,
        count(DISTINCT job_id) AS demand,
        ROUND(
            count(DISTINCT job_id) / (SELECT count(DISTINCT job_id) FROM job_postings) * 100,1
        ) AS demand_pct
FROM bsk
LEFT JOIN dim_sk using (skill_id)
JOIN job_postings using(job_id)
GROUP BY display_name , category
ORDER BY demand DESC