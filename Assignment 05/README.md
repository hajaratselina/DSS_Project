# Assignment 5: Load the `_python` tables

**In short:** we load the `_python` tables from the Assignment 4 CSVs, efficiently: 2,135,283 rows in 5.0 minutes with `pyodbc` (prepared inserts in batches). It can pick up where it left off after a dropped connection, and the tables match the files.

`Assignment5_upload_python.ipynb` loads the 8 Assignment 4 CSVs (`dw_csv`) into the 8 `_python` tables of the warehouse (`Group_ID_21_DB`, schema `Group_ID_21`, Assignment 3's **schema v6**: no bridge tables, media and hashtags as indicators on the posts, and a junk dimension `DIM_FLAGS`). SSIS loads the `_IS` tables in Assignment 7.

**Standard library + `pyodbc` only** (the database driver; no pandas or similar), Python 3.12.7 (compiles on 3.11), *ODBC Driver 18 for SQL Server*, and the university VPN when off campus.

## How to run

```
Project/
├── dw_csv/             input: the 8 CSVs written by Assignment 4
└── Assignment 05/
    └── Assignment5_upload_python.ipynb
```

Open the notebook and run the cells in order. The group login's password is **never stored**: set the environment variable `DSS_DB_PASSWORD` before starting Jupyter, or type it when cell 5.2 asks (it's only kept in memory while the notebook runs, to reconnect). The login defaults to `Group_ID_21` (set `DSS_DB_USER` to change it).

| Section | What it does |
|---|---|
| 5.0 | The 8 tables in load order, with their columns and SQL types (from `Assignment3_DataWarehouse_v6.sql`) |
| 5.1 | Checks every value in every file **before** connecting: headers, types, text lengths, required columns, and the number of fields per row |
| 5.2 | Connects (Driver 18, encryption on, server certificate trusted) and shows the current row counts |
| 5.3 | Empties the `_python` tables (facts first) |
| 5.4 | Loads the tables: one prepared `INSERT ... VALUES (?, ...)` per table, `fast_executemany`, parameter types declared with `setinputsizes`, batches of 10,000 rows with a commit per batch; dimensions -> posts -> facts. **Restartable:** if the connection drops, it reconnects and carries on from the last committed batch (after a failure, run 5.4 again, not 5.3) |
| 5.5 | Checks: rows per table = rows per file, events per type, every event joins to its post, author and date, and how many events point to each unknown member (-1) |

## Result of the run (1 Dec 2026, schema v6)

**2,135,283 rows in 5.0 minutes, all checks passed.** This run reloaded the warehouse after the schema script was run again by mistake (1 Dec, 11:17) and recreated every table empty. The script now stops if the tables have data. The first v6 run (30 Nov) loaded the same rows in 29.1 minutes and lost the VPN once, during `DIM_POST_python`: it reconnected, found 140,000 rows committed and carried on from row 140,001. (The v5 run on 25 Nov: 2,135,267 rows in 9.2 minutes.)

| Table | Rows |
|---|---|
| `DIM_DATE_python` | 1,691 |
| `DIM_TIME_python` | 25 |
| `DIM_EVENT_TYPE_python` | 4 |
| `DIM_CATEGORY_python` | 15 |
| `DIM_FLAGS_python` | 16 |
| `DIM_USER_python` | 487,297 |
| `DIM_POST_python` | 929,592 |
| `FACT_EVENTS_python` | 716,643 |

Speed over the VPN on 1 Dec: 15,275 rows/s for the users, 7,040 for the facts, and 5,614 for the 27-column post dimension (more than half the time). On 30 Nov the same rows went almost six times slower. The unknown members are as in Assignment 1: 106,949 events with an unknown acting user and 1,742 with the unknown date and hour (the placeholder dates, L-01); no unknown post, author or category.

**An earlier fix (schema v4, 22 Nov):** the 5.1 check found one hashtag of 464 characters in a 200-character column, so we widened the column to 500. Since schema v5 there's no hashtag table, only `hashtag_count` on the post (`DECISIONS.md` W7, W16).

## Final check

The notebook checks the upload as it runs. We ran `Assignment3_check_schema.sql` and `Assignment7_check_dimensions.sql` again on the final database: the `_python` tables have the row counts in the table above (`FACT_EVENTS_python` 716,643), and the `_IS` dimensions are identical to them.
