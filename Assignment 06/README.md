# Assignment 6: Download 5% of the server's events into JSON

**In short:** we download at least 5% of the server's events to JSON. We take the events with `event_id % 20 = 0`: exactly 1,972,879 events (5.000%). We went with this systematic sample because it's exact, it's the same on every run, and it's selected on the server. Its shares of event types, years and unknown users match the full table within 0.019 points.

`Assignment6_download_events.ipynb` downloads 5% of `ProjectAdditionalData2627.dbo.events` (the server's full events table, 2022-2024) into one JSON file. As the clarification sheet says, the 5% only comes from that table and the assignment is **standalone**: no other assignment reads the file.

**Standard library + `pyodbc` only** (no pandas or similar), *ODBC Driver 18 for SQL Server*, and the university VPN. Same connection settings as Assignment 5: login `Group_ID_21`, with the password from the environment variable `DSS_DB_PASSWORD` or typed when the cell asks (never stored).

## How to run

```
Project/
├── json_download/      output: events_5pct.json (210 MB, not in the repository)
└── Assignment 06/
    └── Assignment6_download_events.ipynb
```

Run the cells in order. It takes about two minutes in all.

## How we pick the 5%

The events with `event_id % 20 = 0`. The server's `event_id` runs from 1 to 39,457,587 with no gaps, so this gives exactly **1,972,879 events (5.000%)**, the same on every run, picked on the server (only the 5% goes over the network). What we didn't use: `ORDER BY NEWID()` (sorts the whole table), `TABLESAMPLE` (whole pages, so the size varies), a stratified sample (reads every row). See `DECISIONS.md`, L8.

## The file

One valid JSON array, written while reading (`fetchmany` in chunks of 50,000, so memory stays small): `[`, then one object per line, then `]`. Each object keeps the server's five columns as they are:

```json
{"event_id":20,"event_type":"LI","truth_id":703274,"user_id":-1,"timestamp":"2022-08-19T19:00:46.313"}
```

`user_id = -1` means an unknown user; `timestamp` is the server's time in ISO format.

## Result of the run (2 Dec 2026; first run 23 Nov, same events)

- 1,972,879 events, 210 MB, written in 52 s (89 s on 23 Nov)
- **File check passed:** read back as JSON, 1,972,879 objects (= the server's count), five keys each, ids increasing multiples of 20
- **A systematic 1-in-20 sample:** its shares of event types, years and unknown users differ from the full table by at most 0.019 points. That shows the sample matches the table on these shares. It doesn't prove it's representative for every question

| | Full table | Sample |
|---|---|---|
| `LI` | 64.23% | 64.22% |
| `RET` | 24.74% | 24.76% |
| `REP` | 8.40% | 8.40% |
| `CR` | 2.62% | 2.62% |
| 2022 / 2023 / 2024 | 88.87 / 0.51 / 10.62% | 88.87 / 0.51 / 10.63% |
| unknown user | 14.61% | 14.60% |

## Final check

We ran the server checks again (`Assignment3_server_checks.sql`, `Assignment7_check_facts.sql`): the server still has 39,457,587 events, so the 1-in-20 sample of 1,972,879 events is still a sample of that table.
