# CLAUDE.md

Project-specific instructions. They add to the global CLAUDE.md and override it where stated.

## Context

- dbt skeleton project for the Iceberg lab `../iceberg-platform-poc`
  (GitHub `sramazzina/iceberg-platform-poc`). The user reuses it as a template for dbt exercises.
- The user is learning dbt. Explain dbt concepts (ref, materializations, incremental,
  tests, Jinja, targets) briefly when they come up. The infrastructure side (Spark, Iceberg,
  Docker, S3) is known: no need to explain it.
- `README.md` is the user guide. Keep it in sync with every change to the setup, in the same
  style (ASD-STE100: short sentences, one action per step, one command per code block).

## Overrides of the global CLAUDE.md

- No Maven, no CI: "tests" means dbt data tests, and verification means a live `dbt build`
  against the lab (see Verification). Every new model needs a YAML entry with a description
  and at least `unique` / `not_null` on its key.
- The CI-cost rules do not apply (no GitHub Actions workflow in this repository).
- Branches, PRs and GitHub issues: only for changes to the skeleton itself (configuration,
  profiles, macros, the example, README, requirements). dbt exercises in a project copied
  from the skeleton go directly to `main`, without issue, branch or PR.

## The lab: rules

- Never start, stop or reconfigure the lab. Never run `make reset` or `docker compose down -v`.
  Never print the lab `.env`. If `spark-thrift` is not running, ask the user to add `thrift`
  to `COMPOSE_PROFILES` and run `make up`.
- Do not create files in the lab repository. `scenarios/` is not git-ignored there.
  To test dbt inside the `spark` container, `docker cp` the project into `/tmp` of the
  container, and remove it after the test.
- Run `docker compose` commands from `../iceberg-platform-poc`. Use `exec -T ... </dev/null`
  for non-interactive commands (beeline waits for input otherwise).

## Verified facts (do not re-discover)

- Connection: `dbt-spark` method `thrift`, `auth: NOSASL` (mandatory: no `thrift_sasl`).
  The catalog is set only by `server_side_parameters: {"set:hiveconf:spark.sql.defaultCatalog": <catalog>}`.
- PyHive runs `USE default`: the namespace `<catalog>.default` must exist. Never drop it.
- Every model and seed needs `+file_format: iceberg` (else `USING parquet`, rejected).
- Materialization default `table`. No views on `polaris` (dropped-view metadata stays).
- Target `rest`: `threads: 1` (SQLite `SQLITE_BUSY`). Its Compose profile is `baseline`, not `rest`.
- `macros/generate_schema_name.sql` keeps custom schema names as they are; keep it.
- dbt reads `profiles.yml` from the current directory. In the lab `spark` container
  `DBT_PROFILES_DIR=/workspace/dbt`: pass `--profiles-dir .` and `-e LAB_THRIFT_HOST=spark-thrift`.
- Host Python: the system Python 3.13 has no `venv` module. Use the uv Python
  (`~/.local/share/uv/python/cpython-3.11-*`) for `.venv`. Verified: 3.11.14 (host), 3.10.12 (container).
- Table locations: `s3://$S3_BUCKET/<catalog>/<namespace>/<table>_<uuid>`.
- Drop policy (same as the lab `elt/tpch_clean.py`):
  - `nessie`: `DROP TABLE` without `PURGE` (GC disabled, `PURGE` fails), then
    `aws s3 rm --recursive` of the namespace prefix from the `spark` container;
  - `polaris`: `DROP TABLE ... PURGE`;
  - `rest`: `DROP TABLE ... PURGE`, then `aws s3 rm` of what is left.
- The Nessie snapshot list of a table shows only the snapshot of the current commit
  (an incremental merge does not show as a second snapshot). To prove a merge, read
  `target/run/<project>/models/.../<model>.sql` (it must contain `merge into`).
- dbt prints a "dbt v2 is available" banner: ignore it, keep the pinned versions.

## Verification (before reporting success)

1. `.venv/bin/pip check`
2. `.venv/bin/dbt debug`, `dbt seed`, `dbt build`; for incremental models, `dbt build` a second time.
3. Check the tables with SQL (beeline on `spark-thrift`, fully qualified names).
4. Clean up every table and namespace that the verification created (drop policy above),
   then check that no file is left under the namespace prefixes. Then `dbt clean`.
