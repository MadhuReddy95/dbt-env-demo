# dbt-env-demo

A tiny, self-contained dbt + DuckDB project that shows how to drive a
multi-environment setup with environment variables, with a guard that refuses
unknown environments before any SQL runs.

No credentials or cloud warehouse needed: it builds locally into a DuckDB file,
so you can clone it and run every command below.

## The idea: two independent knobs

This demo separates two questions that are easy to conflate:

1. **Which data do I READ?** Controlled by the `DBT_ENV` variable.
2. **Where do I WRITE, and am I a deployed run?** Controlled by the dbt
   *target* (`dev` vs `prod`).

Keeping them separate avoids two footguns: a typo in `DBT_ENV` silently reading
the wrong data, and a local machine writing into clean production schemas just
because someone exported an env var.

### 1. `DBT_ENV` chooses the source schema

`models/sources.yml` maps `DBT_ENV` to a schema suffix with an inline lookup:

```yaml
schema: "raw{{ {'prod':'','stage':'_stg','tst':'_tst','dev':''}[env_var('DBT_ENV','dev')] }}"
```

| `DBT_ENV`       | reads from | why                       |
|-----------------|------------|---------------------------|
| `dev` (default) | `raw`      | sandbox reads real source |
| `prod`          | `raw`      | production source         |
| `stage`         | `raw_stg`  | isolated stage copy       |
| `tst`           | `raw_tst`  | isolated test copy        |

`dbt compile` resolves `stg_orders` to `from "dev"."raw"."raw_orders"`; with
`DBT_ENV=stage` the same model file, unchanged, resolves it to
`from "dev"."raw_stg"."raw_orders"`. One environment variable repoints every
source: no code edit, no per-source switching.

### 2. The target chooses the output schema

`profiles.yml` defines two targets. The target you pick decides where models are
written:

| target | output schema           | meaning                          |
|--------|-------------------------|----------------------------------|
| `dev`  | `dbt_<user>` (your own) | namespaced, safe for local work  |
| `prod` | `main` (clean)          | shared, deployed output          |

`macros/environment.sql` provides `is_deployed()`, which returns `true` only when
`target.name == 'prod'`. Model and macro code can branch on that to gate
deployment-only behavior, independent of whatever `DBT_ENV` is set to.

### 3. An unknown environment aborts immediately

`dbt_project.yml` registers an `on-run-start` hook:

```yaml
on-run-start: "{{ assert_valid_env() }}"
```

`assert_valid_env()` calls `dbt_env()`, which validates `DBT_ENV` against
`['prod', 'stage', 'tst', 'dev']` and raises on anything else. In current dbt the
hook is rendered even by `dbt parse`, so a typo is caught before any model runs:

```
Unknown DBT_ENV: 'stgae'. Valid: prod, stage, tst, dev
```

## Run it

```bash
# Windows (PowerShell)
python -m venv venv
venv\Scripts\activate
pip install dbt-duckdb

# macOS / Linux
# python -m venv venv && source venv/bin/activate && pip install dbt-duckdb
```

```bash
dbt seed        # load the sample raw_orders rows
dbt compile     # dev: stg_orders reads schema "raw"
```

Switch environment with an env var (the source schema changes in the compiled
SQL under target/compiled/...):

```powershell
# Windows (PowerShell)
$env:DBT_ENV="stage"; dbt compile --target prod    # reads schema "raw_stg"
Remove-Item Env:\DBT_ENV

# guard rail: an unknown env aborts, even on parse
$env:DBT_ENV="stgae"; dbt parse                     # ERROR: Unknown DBT_ENV: 'stgae'
Remove-Item Env:\DBT_ENV
```

```bash
# macOS / Linux equivalents
DBT_ENV=stage dbt compile --target prod
DBT_ENV=stgae dbt parse
```

A project-local `profiles.yml` lives in the repo root, so dbt picks it up
automatically without `--profiles-dir`.

## Layout

```
dbt_project.yml          project config + on-run-start guard
profiles.yml             dev / prod DuckDB targets
macros/environment.sql   dbt_env(), is_deployed(), assert_valid_env()
models/sources.yml       DBT_ENV -> source schema mapping
models/staging/stg_orders.sql
models/marts/orders.sql
seeds/raw_orders.csv     sample data
```
