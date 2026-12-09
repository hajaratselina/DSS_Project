# Assignment 6 · Download 5% of the server's events into JSON

**In short:** download at least 5% of the server's events to JSON. We take the events with `event_id % 20 = 0`: exactly 1,972,879 events (5.000%). This systematic sample was chosen because it is exact, the same on every run, and selected on the server; its shares of event types, years and unknown users match the full table within 0.019 points.

`Assignment6_download_events.ipynb` downloads 5% of `ProjectAdditionalData2627.dbo.events` (the server's full events table, 2022–2024) into one JSON file. As the clarification sheet says, the 5% comes only from that table and the assignment is **standalone**: no other assignment reads the file.

**Standard library + `pyodbc` only** (no pandas-like packages), *ODBC Driver 18 for SQL Server*, the university VPN. Same connection settings as Assignment 5: login `Group_ID_21`, password from the environment variable `DSS_DB_PASSWORD` or asked when the cell runs (never stored).

## How to run

```
Project/
├── json_download/      output: events_5pct.json (210 MB, not in the repository)
└── Assignment 6/
    └── Assignment6_download_events.ipynb
```

Run the cells in order; about two minutes in all.

## How the 5% is chosen

The events with `event_id % 20 = 0`. The server's `event_id` runs from 1 to 39,457,587 without gaps, so this is exactly **1,972,879 events (5.000%)**, the same on every run, selected on the server (only the 5% crosses the network). Not used: `ORDER BY NEWID()` (sorts the whole table), `TABLESAMPLE` (whole pages, size varies), a stratified sample (reads every row). See `DECISIONS.md`, L8.

## The file

One valid JSON array, written while reading (`fetchmany` in chunks of 50,000, so memory stays small): `[`, one object per line, `]`. Each object keeps the server's five columns as they are:

```json
{"event_id":20,"event_type":"LI","truth_id":703274,"user_id":-1,"timestamp":"2022-08-19T19:00:46.313"}
```

`user_id = -1` means an unknown user; `timestamp` is the server's time in ISO format.

## Result of the run (2 Dec 2026; first run 23 Nov, same events)

- 1,972,879 events, 210 MB, written in 52 s (89 s on 23 Nov)
- **File check passed:** read back as JSON, 1,972,879 objects (= the server's count), five keys each, ids increasing multiples of 20
- **A systematic 1-in-20 sample:** its shares of event types, years and unknown users differ from the full table by at most 0.019 points. That shows the sample matches the table on these shares; it is not a proof that it is representative for every question

| | Full table | Sample |
|---|---|---|
| `LI` | 64.23% | 64.22% |
| `RET` | 24.74% | 24.76% |
| `REP` | 8.40% | 8.40% |
| `CR` | 2.62% | 2.62% |
| 2022 / 2023 / 2024 | 88.87 / 0.51 / 10.62% | 88.87 / 0.51 / 10.63% |
| unknown user | 14.61% | 14.60% |
