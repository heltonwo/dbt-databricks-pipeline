{% set roles = dbt_utils.get_column_values(table=ref('stg_job_postings'), column='search_term') %}


{% for role in roles -%}
    SELECT search_term, 
    count(*) AS n_job
    FROM {{ ref('stg_job_postings') }}
    WHERE search_term = '{{ role }}'
    GROUP BY search_term
    {% if not loop.last %}
        UNION ALL
    {% endif -%}
{%- endfor %}