# Assignment 5 · Load the `_python` tables

`Assignment5_upload_python.ipynb` loads the 7 CSVs of Assignment 4 (`dw_csv`) into the 7 `_python` tables of the warehouse (`Group_ID_21_DB`, schema `Group_ID_21`, **schema v5** of Assignment 3: no bridge tables; media and hashtags are indicators on the posts). The `_IS` tables are loaded by SSIS in Assignment 7.

**Standard library + `pyodbc` only** (the database driver; no pandas-like packages), Python 3.9 or newer, *ODBC Driver 18 for SQL Server*, and the university VPN when off campus.

## How to run

```
Project/
├── dw_csv/             input: the 7 CSVs written by Assignment 4
└── Assignment 5/
    └── Assignment5_upload_python.ipynb
```

Open the notebook and run the cells in order. The password of the group login is **never stored**: set the environment variable `DSS_DB_PASSWORD` before starting Jupyter, or type it when cell 5.2 asks (it is kept in memory only while the notebook runs, to reconnect). The login defaults to `Group_ID_21` (`DSS_DB_USER` to change it).

| Section | What it does |
|---|---|
| 5.0 | The 7 tables in load order, with their columns and SQL types (from `Assignment3_DataWarehouse_v5.sql`) |
| 5.1 | Checks every value of every file **before** connecting: headers, types, text lengths, required columns |
| 5.2 | Connects (Driver 18, encryption on, server certificate trusted) and shows the current row counts |
| 5.3 | Empties the `_python` tables (facts first) |
| 5.4 | Loads the tables: one prepared `INSERT … VALUES (?, …)` per table, `fast_executemany`, parameter types declared with `setinputsizes`, batches of 10,000 rows with a commit per batch; dimensions → posts → facts. **Restartable:** on a dropped connection it reconnects and goes on from the last committed batch (run 5.4 again after a failure, not 5.3) |
| 5.5 | Checks: rows per table = rows per file, events per type, every event joins to its post, author and date |

## Result of the run (25 Nov 2026, schema v5)

**2,135,267 rows in 9.2 minutes, all checks passed.** The VPN dropped the connection once (during `DIM_POST_python`); the load reconnected, found 240,000 rows committed and went on from row 240,001.

| Table | Rows |
|---|---|
| `DIM_DATE_python` | 1,691 |
| `DIM_TIME_python` | 25 |
| `DIM_EVENT_TYPE_python` | 4 |
| `DIM_CATEGORY_python` | 15 |
| `DIM_USER_python` | 487,297 |
| `DIM_POST_python` | 929,592 |
| `FACT_EVENTS_python` | 716,643 |

Speed over the VPN: 6,000–8,000 rows/s for the narrow tables, 2,500 rows/s for the 27-column post dimension (two thirds of the time). Unknown members as in Assignment 1: 106,949 events with an unknown acting user, 1,750 with an unknown hour; no unknown post, category or date.

**Earlier fix (schema v4, 22 Nov):** the check of 5.1 found one hashtag of 464 characters against a 200-character column; the column was widened to 500. Since schema v5 there is no hashtag table, only `hashtag_count` on the post (`DECISIONS.md` W7, W16).
