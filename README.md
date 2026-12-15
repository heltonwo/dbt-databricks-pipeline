# 🚀 dbt + Databricks Job Market Pipeline

![dbt](https://img.shields.io/badge/dbt-2.0-orange)
![Databricks](https://img.shields.io/badge/Databricks-Unity%20Catalog-red)
![Python](https://img.shields.io/badge/Python-3.12-blue)

An end-to-end analytics engineering project that transforms 12 months of raw job postings (July 2025 – June 2026) into tested, documented marts using **dbt 2** and **Databricks**. The pipeline is orchestrated by a **Databricks Job**, and the dbt documentation is published with **GitHub Pages**.

---

## 📌 Overview

| What I Built | How I Implemented | Where to Look |
|---|---|---|
| **dbt pipeline** | Raw → staging → intermediate → marts (star schema) | [`analytics/models`](analytics/models) |
| **Data tests** | `not_null`, `unique`, `relationships`, a custom generic test and a unit test | [`marts_property.yml`](analytics/models/marts/marts_property.yml) |
| **Incremental load & history** | `merge` fact table and an SCD Type 2 snapshot | [`fct_job_postings.sql`](analytics/models/marts/fct_job_postings.sql), [`snapshots.yml`](analytics/snapshots/snapshots.yml) |
| **Hosted dbt docs** | Lineage, descriptions and column-level metadata | [Live docs site](https://heltonwo.github.io/dbt-databricks-pipeline/) |
| **Orchestration** | Databricks Job: `load_raw` → `dbt_build` | [`scripts/load_raw.py`](scripts/load_raw.py) |
| **Environments** | Separate `dev` and `prod` catalogs | [`generate_schema_name`](analytics/macros/generate_schema_name.sql) |

**Key figures**

| Metric | Value |
|---|---|
| Raw job posting rows (one per posting per scrape) | 843,097 |
| Raw posting–skill rows | 3,304,574 |
| Skill taxonomy (seed) | 1,422 skills |
| dbt project (models / seeds / snapshots / tests) | 8 / 1 / 1 / 25 |
| Full pipeline run (ingestion + dbt build) | ~3 minutes on serverless compute |

The source is a static, public dataset (monthly files from July 2025 to June 2026, released with the course).

---

## 🏗️ Architecture

![Pipeline architecture](images/arch_pipeline.png)

**Model lineage**

```mermaid
flowchart LR
    subgraph EL["Extract & Load — Job task 1: load_raw"]
        R0["GitHub Release<br/>dataset-v1 (parquet)"] --> R1[("Unity Catalog Volume<br/>raw.jobs.files")]
        R1 --> R2["raw.jobs<br/>raw_job_postings<br/>raw_job_skills"]
    end
    subgraph T["Transform — Job task 2: dbt_build"]
        S1["stg_job_postings"]
        S2["stg_job_skills"]
        I1["int_skill_observations"]
        SD["seed: skill_categories"]
        F1["fct_job_postings<br/>(incremental merge)"]
        D1["dim_company"]
        D2["dim_skill"]
        B1["bridge_job_skills"]
        SN["snapshot:<br/>job_postings_snapshot"]
    end
    R2 --> S1
    R2 --> S2
    S1 --> F1
    S1 --> SN
    S2 --> I1
    S2 --> B1
    F1 --> D1
    F1 --> B1
    I1 --> D2
    SD --> D2
```

**Data layers**

| Layer | Schema | Materialization | Models |
|---|---|---|---|
| Raw (bronze) | `raw.jobs` | Tables landed by `scripts/load_raw.py` | `raw_job_postings`, `raw_job_skills` |
| Staging | `staging` | View (one ephemeral model) | `stg_job_postings`, `stg_job_skills`, `stg_job_postings_current` |
| Intermediate | `intermediate` | View | `int_skill_observations` |
| Marts | `marts` | Table (fact is incremental) | `fct_job_postings`, `dim_company`, `dim_skill`, `bridge_job_skills` |
| Seeds | `seeds` | Table | `skill_categories` |
| Snapshots | `snapshots` | SCD Type 2 | `job_postings_snapshot` |

Guiding principle: **staging cleans, intermediate thinks, marts serve.**

**Dimensional model**

| Model | Grain | Purpose |
|---|---|---|
| `fct_job_postings` | One row per job posting (latest scrape wins) | Core fact: title, company, location, schedule, salary, benefit flags |
| `dim_company` | One row per company | Posting counts and average yearly USD salary |
| `dim_skill` | One row per skill | Taxonomy from the seed plus observed demand |
| `bridge_job_skills` | One row per (`job_id`, `skill_keyword`) | Many-to-many link between postings and skills |
| `int_skill_observations` | One row per `skill_id` | Per-skill demand counts, computed once |

---

## ✅ Data Quality

Tests run as part of every `dbt build`:

- **Data tests:** `not_null`, `unique`, `relationships` and `accepted_values` across staging and marts, plus referential checks between the bridge, the fact and the skill dimension.
- **Custom generic test:** `non_negative`, applied to all parsed salary columns.
- **Singular test:** a salary sanity check that flags yearly USD salaries of 1,000,000 or more.
- **Unit test:** `test_parse_salary_shape` validates the salary macro on a range, a single value and a missing salary.
- **Severity strategy:** known, explainable data quirks run with `warn` so they stay visible without blocking the build.

```bash
dbt build                                # models, seeds, snapshots and tests
dbt test --select "test_type:unit"       # unit tests only
```

---

## 🔄 Orchestration

A Databricks Job named `dbt-databricks-pipeline`, with its source linked to the `main` branch of this repository, runs on serverless compute.

**Steps**

1. **`load_raw`** — runs `scripts/load_raw.py`. It creates the `raw` catalog, the `jobs` schema and the landing Volume, downloads the dataset and lands the raw tables. It is safe to rerun: files already in the Volume are skipped.
2. **`dbt_build`** — runs after `load_raw` succeeds and executes `dbt deps`, `dbt debug` and `dbt build` against the `prod` catalog of a serverless SQL warehouse.

The job runs on a 30-day schedule and can also be launched on demand.

**Schema placement.** Because of the custom `generate_schema_name` macro, the default schema configured on the task does not affect where models land. Every layer is written to its own schema (`staging`, `intermediate`, `marts`, `seeds`, `snapshots`) inside the target catalog.

---

## 📚 dbt Documentation

Browse the lineage graph, model descriptions, column metadata and tests on the [live docs site](https://heltonwo.github.io/dbt-databricks-pipeline/). The site is generated with `dbt docs generate` and served from the `docs/` folder through GitHub Pages.

---

## 🛠️ Run It Locally

**Prerequisites**

- Python 3.12 or later and [uv](https://docs.astral.sh/uv/)
- A Databricks workspace with Unity Catalog and a SQL warehouse (developed on Databricks Free Edition)
- A personal access token with permission to run SQL and write

**1. Install dependencies**

```bash
git clone https://github.com/heltonwo/dbt-databricks-pipeline.git
cd dbt-databricks-pipeline
uv sync
source .venv/bin/activate        # macOS / Linux
.venv\Scripts\activate           # Windows
```

**2. Land the raw data**

Import `scripts/load_raw.py` into Databricks as a notebook (Workspace → Import) and run all cells. It creates `raw.jobs.raw_job_postings` and `raw.jobs.raw_job_skills`.

**3. Configure the connection**

Create the catalogs used by your targets (`dev`, `prod`) in Unity Catalog, then add this to `~/.dbt/profiles.yml`:

```yaml
databricks:
  target: dev
  outputs:
    dev:
      type: databricks
      catalog: dev
      schema: default
      host: <your-workspace>.cloud.databricks.com
      http_path: /sql/1.0/warehouses/<warehouse-id>
      token: "{{ env_var('DATABRICKS_TOKEN') }}"
      threads: 4
    prod:
      type: databricks
      catalog: prod
      schema: default
      host: <your-workspace>.cloud.databricks.com
      http_path: /sql/1.0/warehouses/<warehouse-id>
      token: "{{ env_var('DATABRICKS_TOKEN') }}"
      threads: 4
```

Provide the token through an environment variable. It is never stored in the repository.

```bash
export DATABRICKS_TOKEN="<your-token>"          # macOS / Linux
$env:DATABRICKS_TOKEN = "<your-token>"          # Windows PowerShell
```

**4. Build the project**

```bash
cd analytics
dbt deps       # installs dbt_utils
dbt debug      # validates the connection
dbt build      # seeds, models, snapshots and tests
```

**5. (Optional) Backfill the snapshot history**

Run `scripts/backfill_job_postings_snapshot.sql` once in the Databricks SQL editor. It rebuilds the SCD Type 2 history at daily grain from the staging scrape log; subsequent builds continue from there. The script targets the `dev` catalog, so adjust the catalog name for other environments.

---

## 🧰 Tech Stack

| Tool | Purpose |
|---|---|
| **dbt 2.0** | Transformation, testing, snapshots and documentation (Databricks adapter built in) |
| **Databricks** | Unity Catalog, Volumes, serverless SQL warehouse and Jobs (Free Edition) |
| **Python 3.12 + uv** | Ingestion notebook and reproducible environments via `uv.lock` |
| **GitHub Pages** | Hosting for the dbt documentation site |
| **Git / GitHub** | Version control; the Databricks Job reads this repository |

---

## 📝 Engineering Notes

- **Deterministic schema naming.** A custom `generate_schema_name` macro lands each layer in a clean schema (`staging`, `intermediate`, `marts`, `seeds`). Environments are separated by **catalog** (`dev` / `prod`) instead of schema prefixes.
- **Reusable salary parsing.** The `parse_salary` macro extracts lower and upper bounds from free-text salaries, handling ranges, single values and `K` / `M` suffixes. Pay period and currency are derived alongside, and `salary_avg` is computed from the bounds.
- **Jinja-generated benefit flags.** The `has_*` columns (health insurance, dental insurance, paid time off, no degree mentioned) are generated from a list in a loop, with a `slugify` macro for column names.
- **Grain control in the fact table.** Postings without an ID are excluded, and repeated scrapes of the same posting are deduplicated so the latest scrape wins.
- **Incremental merge.** `fct_job_postings` merges on `job_id` and only reprocesses scrapes on or after the latest loaded `search_date`.
- **Seed as the dimensional spine.** `dim_skill` starts from the seed taxonomy and left-joins observed counts, so every known skill exists even with zero postings.
- **Re-grain once, in intermediate.** 3.3M (job, skill) rows collapse into per-skill counts a single time and are reused downstream.
- **History with SCD Type 2.** A `check`-strategy snapshot tracks changes to posting attributes, with a backfill script that rebuilds the history from the scrape log.

**Known data notes**

- **Missing and repeated IDs.** Some raw rows have no `job_id`; they are excluded from the fact table. A posting scraped on several days appears several times in staging, and the fact keeps the latest scrape.
- **Schedule types.** `job_schedule_type` includes combined values such as "Full-time and Part-time", and nulls. The `accepted_values` test runs with `warn` severity for this reason.
- **Salary assumptions.** When a salary has no currency marker it is stamped `USD`, a documented assumption. `salary_avg` is unit-agnostic, so pair it with the `salary_period` and `salary_currency` filters (for example, `USD` and `year` for comparable annual pay).
- **Salary sanity.** A singular test warns when a yearly USD salary reaches 1,000,000 or more, which usually points to a parsing or source issue.

---

## 🗂️ Project Layout

```text
.
├── analytics/                  # dbt project
│   ├── analyses/               # ad-hoc analysis (e.g. in-demand skills)
│   ├── macros/                 # generate_schema_name, parse_salary, slugify
│   ├── models/
│   │   ├── source.yml          # raw.jobs sources
│   │   ├── staging/
│   │   ├── intermediate/
│   │   └── marts/
│   ├── seeds/                  # skill_categories taxonomy
│   ├── snapshots/              # SCD Type 2 job postings history
│   ├── tests/                  # singular and generic tests
│   ├── dbt_project.yml
│   └── packages.yml
├── docs/                       # generated dbt docs, served via GitHub Pages
├── images/
│   ├── arch_pipeline.png       # architecture diagram
│   └── databricks_job_run.png  # Databricks Job execution run
├── scripts/
│   ├── load_raw.py             # Databricks notebook: download and land raw data
│   └── backfill_job_postings_snapshot.sql
├── pyproject.toml
└── uv.lock
```

---

 