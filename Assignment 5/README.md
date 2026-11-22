# Assignment 5 · Load the `_python` tables

`Assignment5_upload_python.ipynb` loads the 11 CSVs of Assignment 4 (`dw_csv`) into the 11 `_python` tables of the warehouse (`Group_ID_21_DB`, schema `Group_ID_21`, schema v4 of Assignment 3). The `_IS` tables are loaded by SSIS in Assignment 7.

**Standard library + `pyodbc` only** (the database driver; no pandas-like packages), Python 3.9 or newer, *ODBC Driver 18 for SQL Server*, and the university VPN when off campus.

## How to run

```
Project/
├── dw_csv/             input: the 11 CSVs written by Assignment 4
└── Assignment 5/
    └── Assignment5_upload_python.ipynb
```

Open the notebook and run the cells in order. The password of the group login is **never stored**: set the environment variable `DSS_DB_PASSWORD` before starting Jupyter, or type it when cell 5.2 asks. The login defaults to `Group_ID_21` (`DSS_DB_USER` to change it). The notebook empties the `_python` tables before loading (5.3), so it can be run again.

| Section | What it does |
|---|---|
| 5.0 | The 11 tables in load order, with their columns and SQL types (from `Assignment3_DataWarehouse_v4.sql`) |
| 5.1 | Checks every value of every file **before** connecting: headers, types, text lengths, required columns |
| 5.2 | Connects (Driver 18, encryption on, server certificate trusted) and shows the current row counts |
| 5.3 | Empties the `_python` tables (facts and bridges first) |
| 5.4 | Loads the tables: one prepared `INSERT … VALUES (?, …)` per table, `fast_executemany`, parameter types declared with `setinputsizes`, batches of 10,000 rows with a commit per batch; dimensions → posts → bridges → facts |
| 5.5 | Checks: rows per table = rows per file, events per type, every event joins to its post, author and date |

## Result of the run (22 Nov 2026)

**4,047,693 rows in 9.8 minutes, all checks passed.**

| Table | Rows |
|---|---|
| `DIM_DATE_python` | 1,691 |
| `DIM_TIME_python` | 25 |
| `DIM_EVENT_TYPE_python` | 4 |
| `DIM_CATEGORY_python` | 15 |
| `DIM_USER_python` | 487,297 |
| `DIM_MEDIA_python` | 184,876 |
| `DIM_HASHTAG_python` | 71,962 |
| `DIM_POST_python` | 929,592 |
| `BRIDGE_POST_MEDIA_python` | 155,188 |
| `BRIDGE_POST_HASHTAG_python` | 1,500,400 |
| `FACT_EVENTS_python` | 716,643 |

Speed over the VPN: about 15,000 rows/s for the narrow bridges, 3,300 rows/s for the 24-column post dimension (almost half the time). Unknown members as in Assignment 1: 106,949 events with an unknown acting user, 1,750 with an unknown hour; no unknown post, category or date.

**Fix made on the way:** the check of 5.1 found one hashtag of 464 characters against `NVARCHAR(200)`. The hashtag column was widened to `NVARCHAR(500)` in `DIM_HASHTAG_python` and `DIM_HASHTAG_IS` (`ALTER TABLE … ALTER COLUMN hashtag NVARCHAR(500) NOT NULL`) and in `Assignment3_DataWarehouse_v4.sql`, rather than cut (a cut hashtag could clash with another under the unique rule). See `DECISIONS.md`, W7 and L7.
