# dbt-project-iceberg-lab

## Purpose

This project is a skeleton dbt project for the Iceberg lab
[sramazzina/iceberg-platform-lab](https://github.com/sramazzina/iceberg-platform-lab).
Use it as a template for dbt exercises.
The name of the dbt project (in `dbt_project.yml`) is `lab_dbt_skeleton`.
Change it when you start a new exercise.
It contains a working configuration and a small example.
The example needs no external data.

## How it works

dbt uses the adapter `dbt-spark` with the method `thrift`.
The adapter connects to the Spark Thrift Server of the lab.
Spark writes the tables to an Iceberg catalog: `nessie`, `polaris` or `rest`.
The catalog keeps the data files in AWS S3 or in RustFS (local).

```mermaid
flowchart LR
    dbt["dbt-core"] --> adapter["dbt-spark (thrift)"]
    adapter -->|"127.0.0.1:10000"| thrift["Spark Thrift Server"]
    thrift --> catalog["Iceberg catalog<br/>nessie / polaris / rest"]
    catalog --> storage["AWS S3 or RustFS"]
```

The dbt target selects the catalog.
Each target sets the Spark default catalog of the Thrift session.
In Spark, a dbt schema is an Iceberg namespace of that catalog.

The example has these parts:

| Resource | Type | Namespace |
| --- | --- | --- |
| `sample_orders` | seed (10 rows) | `skeleton_raw` |
| `stg_orders` | table | `skeleton_staging` |
| `orders_by_status` | table | `skeleton_marts` |
| `fct_orders_incremental` | incremental (merge) | `skeleton_marts` |

All models are Iceberg tables (`+file_format: iceberg`).
Views are possible on `nessie` and `rest`.
Do not use views on `polaris`: Polaris does not delete the metadata file of a dropped view.

## Prerequisites

- The lab repository, cloned, with `.env` configured.
  See the README of the lab.
- Docker.
- Python 3.10, 3.11 or 3.12, with `pip` and `venv`.
  This project is verified with Python 3.11.14 on the host
  and with Python 3.10.12 in the lab container.
- `git`. The command `dbt debug` checks for `git`.
- The port 10000 must be free on the host.

> **Note:** On Debian and Ubuntu, the module `venv` is a separate package
> (for example `python3.12-venv`).
> If you cannot install it, use a Python from [uv](https://docs.astral.sh/uv/)
> (`uv python install 3.11`).

## Start the lab for dbt

Do these steps in the lab repository directory.

1. In the lab `.env`, set `COMPOSE_PROFILES` to the catalog and `thrift`.
   Use no spaces. Examples:

   | Catalog | Value |
   | --- | --- |
   | `nessie` | `COMPOSE_PROFILES=nessie,thrift` |
   | `polaris` | `COMPOSE_PROFILES=polaris,thrift` |
   | `rest` | `COMPOSE_PROFILES=baseline,thrift` |

   The Compose profile of the catalog `rest` is `baseline`.

2. Start the lab:

   ```bash
   make up
   ```

3. Create the namespace `default` in the catalog.
   Do this one time for each catalog.
   PyHive runs `USE default` when it opens a session.
   If the namespace `default` does not exist, the connection fails.
   For `nessie`:

   ```bash
   docker compose exec -T spark-thrift beeline \
     -u 'jdbc:hive2://127.0.0.1:10000/;auth=noSasl' -n spark \
     -e "CREATE NAMESPACE IF NOT EXISTS nessie.default" </dev/null
   ```

   For `polaris` or `rest`, replace `nessie.default` with `polaris.default` or `rest.default`.
   Keep `</dev/null`. Without it, beeline waits for input and does not run `-e`.

## Install dbt

Do these steps in the directory of this project.

1. Create a virtual environment:

   ```bash
   python3 -m venv .venv
   ```

2. Activate the virtual environment:

   ```bash
   source .venv/bin/activate
   ```

3. Install the dependencies:

   ```bash
   pip install -r requirements.txt
   ```

4. Check the dependencies:

   ```bash
   pip check
   ```

## Run the project

Do these steps in the directory of this project, with the virtual environment active.

dbt reads `profiles.yml` from the current directory.
You do not need `--profiles-dir`.
dbt looks for `profiles.yml` in this order:

1. the option `--profiles-dir`;
2. the environment variable `DBT_PROFILES_DIR`
   (dbt-core 1.11 and later also read `DBT_ENGINE_PROFILES_DIR`);
3. the current directory;
4. `~/.dbt/`.

If you set `DBT_PROFILES_DIR` in your shell, dbt does not use the file of this project.
In that case, add `--profiles-dir .` to each command.

1. Test the connection:

   ```bash
   dbt debug
   ```

   The output must show `All checks passed!`.

2. Load the seed:

   ```bash
   dbt seed
   ```

3. Build the models and run the tests:

   ```bash
   dbt build
   ```

4. Run `dbt build` again.
   The incremental model now runs a `MERGE INTO` on `order_id`:

   ```bash
   dbt build
   ```

The default target is `nessie`.
To use another catalog, add `--target`.
The catalog must be on in the lab, and its namespace `default` must exist.

```bash
dbt build --target polaris
```

```bash
dbt build --target rest
```

The target `rest` uses one thread.
The SQLite backend of the `rest` catalog fails under concurrent commits.

## Alternative: run dbt inside the lab container

dbt is installed in the lab container `spark`.
In that container, the variable `DBT_PROFILES_DIR` points to the dbt project of the lab
(`/workspace/dbt`).
Thus you must add `--profiles-dir .`.
In the container, the host name of the Thrift Server is `spark-thrift`, not `localhost`.
The variable `LAB_THRIFT_HOST` sets it.

1. Copy or clone this project into the directory `scenarios/` of the lab.
   The container mounts it at `/workspace/scenarios`.
   Do not copy `.venv/`, `target/` or `logs/`.

2. In the lab repository directory, test the connection.
   Replace `<project>` with the name of the project directory:

   ```bash
   docker compose exec -w /workspace/scenarios/<project> \
     -e LAB_THRIFT_HOST=spark-thrift \
     spark dbt debug --profiles-dir .
   ```

3. Build the project:

   ```bash
   docker compose exec -w /workspace/scenarios/<project> \
     -e LAB_THRIFT_HOST=spark-thrift \
     spark dbt build --profiles-dir .
   ```

## Check the results

### With the Spark SQL shell of the lab

1. In the lab repository directory, open the Spark SQL shell on `nessie`:

   ```bash
   make sql-nessie
   ```

2. Show the tables:

   ```sql
   SHOW TABLES IN nessie.skeleton_marts;
   ```

3. Query a table:

   ```sql
   SELECT * FROM nessie.skeleton_marts.orders_by_status;
   ```

### With DBeaver

1. Create a connection of the type **Apache Hive**.
2. Set this URL:

   ```text
   jdbc:hive2://localhost:10000/;auth=noSasl;?spark.sql.defaultCatalog=nessie
   ```

   Keep the `;` in front of `?`.
3. Set the user `spark`. Do not set a password.
4. Use SQL to see the tables.
   The DBeaver navigator does not show Iceberg tables.

## Start a new exercise from the skeleton

1. Copy this project to a new directory.
2. In `dbt_project.yml`, change `name` and the keys `lab_dbt_skeleton` under `models` and `seeds`.
3. Change the profile name in `dbt_project.yml` (`profile`) and in `profiles.yml` (the top key `lab`).
4. Change the namespaces: `schema` in `profiles.yml`
   and the `+schema` values in `dbt_project.yml`.
5. Delete the example files:
   `seeds/sample_orders.csv`, `seeds/_seeds.yml`,
   `models/staging/*` and `models/marts/*`.
6. Keep `macros/generate_schema_name.sql`.
   It keeps the custom schema name as it is (`skeleton_marts`, not `skeleton_skeleton_marts`).
7. Keep `+file_format: iceberg` for all models and seeds.
8. If you use [Claude Code](https://docs.claude.com/en/docs/claude-code), keep `CLAUDE.md`.
   It contains the verified facts about the lab and the verification procedure.
   Change the section "Context": write the purpose of your project
   and your level of experience with dbt.
   Check the paths in the section "Verified facts" (for example the Python path) for your host.

## Clean up

A dropped Iceberg table keeps its data files, unless the drop deletes them.
The procedure is different for each catalog:

| Catalog | Drop | Data files |
| --- | --- | --- |
| `nessie` | `DROP TABLE` without `PURGE` | Delete them with the AWS CLI (step 2) |
| `polaris` | `DROP TABLE ... PURGE` | `PURGE` deletes them |
| `rest` | `DROP TABLE ... PURGE` | `PURGE` deletes them. Delete what is left with the AWS CLI (step 2) |

Nessie disables the Iceberg garbage collection (`gc.enabled=false`):
`DROP TABLE ... PURGE` fails with `Cannot purge table: GC is disabled`.
Do not drop the namespace `default`.

Do these steps in the lab repository directory.

1. Drop the example tables and namespaces.
   For `nessie`:

   ```bash
   docker compose exec -T spark-thrift beeline \
     -u 'jdbc:hive2://127.0.0.1:10000/;auth=noSasl' -n spark \
     -e "DROP TABLE IF EXISTS nessie.skeleton_marts.fct_orders_incremental;
         DROP TABLE IF EXISTS nessie.skeleton_marts.orders_by_status;
         DROP TABLE IF EXISTS nessie.skeleton_staging.stg_orders;
         DROP TABLE IF EXISTS nessie.skeleton_raw.sample_orders;
         DROP NAMESPACE IF EXISTS nessie.skeleton_marts;
         DROP NAMESPACE IF EXISTS nessie.skeleton_staging;
         DROP NAMESPACE IF EXISTS nessie.skeleton_raw;" </dev/null
   ```

   For `polaris` or `rest`, replace `nessie.` with `polaris.` or `rest.`,
   and add `PURGE` at the end of each `DROP TABLE` statement.

2. For `nessie` and `rest`, delete the data files of the namespaces.
   Replace `nessie` with `rest` for the catalog `rest`.
   Do not do this step for `polaris`.

   ```bash
   docker compose exec -T spark bash -c \
     'for ns in skeleton_marts skeleton_staging skeleton_raw; do
        aws s3 rm --recursive "s3://$S3_BUCKET/nessie/$ns/"; done' </dev/null
   ```

3. Make sure that no file is left.
   The command must show nothing:

   ```bash
   docker compose exec -T spark bash -c \
     'aws s3 ls "s3://$S3_BUCKET/nessie/" | grep skeleton_' </dev/null
   ```

Do this step in the directory of this project.

4. Remove the dbt output:

   ```bash
   dbt clean
   ```

## Troubleshooting

| Error | Cause | Fix |
| --- | --- | --- |
| `SCHEMA_NOT_FOUND` when dbt connects | The namespace `default` does not exist in the catalog | Create it. See [Start the lab for dbt](#start-the-lab-for-dbt), step 3 |
| `No module named 'thrift_sasl'` | The output in `profiles.yml` has no `auth: NOSASL` | Add `auth: NOSASL` |
| The models go to `spark_catalog`, not to the Iceberg catalog | The key in `server_side_parameters` is wrong | Use the key `"set:hiveconf:spark.sql.defaultCatalog"`. The key without `set:hiveconf:` is ignored |
| `Connection refused` on port 10000 | The Compose profile `thrift` is not on | Add `thrift` to `COMPOSE_PROFILES` in the lab `.env`, then run `make up` |
| Errors with `USING parquet` | The model or seed has no `+file_format: iceberg` | Set `+file_format: iceberg` in `dbt_project.yml` or in the model config |
| `Cannot purge table: GC is disabled` on `nessie` | Nessie disables the Iceberg garbage collection | Drop the table without `PURGE`, then delete the files. See [Clean up](#clean-up) |
| `SQLITE_BUSY` or `500 Unknown failure` on `rest` | Concurrent commits on the SQLite backend of the `rest` catalog | Use `threads: 1`. Then restart the container: `docker compose restart rest-fixture` (in the lab directory) |

## Security note

The Spark Thrift Server has no authentication.
Any process on the host can connect to port 10000 and read or change all catalogs.
Start the profile `thrift` only on a host that you do not share.
Stop it when you do not use it: remove `thrift` from `COMPOSE_PROFILES`, then run `make up`.

## Versions

| Component | Version |
| --- | --- |
| dbt-core | 1.12.6 |
| dbt-spark (extra `PyHive`) | 1.11.0 |
| PyHive | 0.7.0 |
| thrift | 0.22.0 |
| Python (verified, host) | 3.11.14 |
| Python (lab container) | 3.10.12 |
| Spark (lab) | 4.1.3 (Scala 2.13, Java 17) |
| Iceberg (lab) | 1.11.0 |
| Nessie (lab) | 0.109.0 |
| Apache Polaris (lab) | 1.8.0 |

## License

Apache License 2.0. See [LICENSE](LICENSE).
