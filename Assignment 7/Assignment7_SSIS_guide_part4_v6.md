# Assignment 7: SSIS guide, part 4 (changes for schema v6)

Schema v6 (28 Nov) came out of the team's review of Assignments 1-7. Every change, with its reason and course source, is in `DECISION_LOG.md` (L-01 to L-10). For the two packages it means:

| Change | Package | Decision |
|---|---|---|
| New table `DIM_FLAGS` (16 rows from `dim_flags.csv`) | dimensions | L-09 |
| `DIM_DATE` gains `quarter_key` and `season_key` | dimensions | L-08 |
| Date and hour keys in **US Eastern time** | facts | L-07 |
| A like, retruth or reply at exactly midnight gets the **unknown date and hour (-1)** and `date_usable = 0` | facts | L-01 |
| The fact table gains `media_known` and `flags_key` | facts | L-02, L-09 |
| `StartFrom` back to 0 | facts | L-05 |

`DIM_TIME`, `DIM_USER` and `DIM_POST` keep their columns. Only some values change (new day bands, linked accounts, Eastern creation keys), and they come from the CSVs of Assignment 4. Their Data Flows need no change.

**Before you start:**
- Run `Assignment3_DataWarehouse_v6.sql` in SSMS (16 empty tables).
- Re-run Assignment 4 (the 8 CSVs in `dw_csv`) and Assignment 5.

Basics as in part 1 (section 0): double-click to edit, right-click -> *Execute Task* to test one box, **Shift+F5** to stop, **Ctrl+S** to save.

---

## A. `Load_Dimensions.dtsx`

### A1. The SQL of *Empty _IS tables*

Double-click it -> *SQLStatement* -> **...** -> replace the text with:

```sql
DELETE FROM Group_ID_21.FACT_EVENTS_IS;
DELETE FROM Group_ID_21.DIM_POST_IS;
DELETE FROM Group_ID_21.DIM_USER_IS;
DELETE FROM Group_ID_21.DIM_FLAGS_IS;
DELETE FROM Group_ID_21.DIM_CATEGORY_IS;
DELETE FROM Group_ID_21.DIM_EVENT_TYPE_IS;
DELETE FROM Group_ID_21.DIM_TIME_IS;
DELETE FROM Group_ID_21.DIM_DATE_IS;
```

### A2. The date file has two new columns

`dim_date.csv` now has 14 columns: `quarter_key` after `quarter`, and `season_key` at the end.

1. In **Connection Managers** (bottom), double-click **`dim_date`**.
2. **Columns** page: click **Reset Columns** (bottom right) and answer *Yes*. The preview shows 14 columns, from `date_key` to `season_key`.
3. **Advanced** page: Reset Columns set every type back to string, so set all of them again as in part 1, section 8 (D1), plus the two new ones:

| Column | DataType | NULL allowed |
|---|---|---|
| `quarter_key` | four-byte signed integer [DT_I4] | |
| `season_key` | four-byte signed integer [DT_I4] | |

4. OK. Open the **`DIM_DATE`** Data Flow:
   - **Flat File Source**: double-click; if it asks to refresh the columns, *Yes*. On the **Columns** page all 14 are ticked.
   - **OLE DB Destination**: double-click; if it warns about new columns, *Yes*. In **Mappings**, right-click -> **Map Items by Matching Names**. Check that `quarter_key` and `season_key` have a line and that nothing maps to `<ignore>`.

### A3. A new Data Flow for `DIM_FLAGS`

The quickest way is to copy `DIM_USER`, which has the same pattern: a flat file with 0/1 flags, a Data Conversion, a destination.

1. **Control Flow**: click the `DIM_USER` Data Flow Task, **Ctrl+C**, **Ctrl+V**. Rename the copy **`DIM_FLAGS`** (F2).
2. **The arrows:** put `DIM_FLAGS` between `DIM_CATEGORY` and `DIM_USER`. Delete the green arrow `DIM_CATEGORY -> DIM_USER`, then draw `DIM_CATEGORY -> DIM_FLAGS -> DIM_USER`. The chain becomes:
   ```
   Empty _IS tables → DIM_DATE → DIM_TIME → DIM_EVENT_TYPE → DIM_CATEGORY → DIM_FLAGS → DIM_USER → DIM_POST
   ```
3. **A new Flat File connection:**
   - Open the `DIM_FLAGS` Data Flow and double-click **Flat File Source** -> next to *Flat file connection manager* click **New...**.
   - Name it `dim_flags`, and browse to `dw_csv\dim_flags.csv`.
   - **General** page as in part 1 (section 4b): *Code page* **65001 (UTF-8)**, *Text qualifier* **`"`**, *Header row delimiter* {CR}{LF}, **Column names in the first data row** ticked.
   - **Advanced** page:

| Column | DataType |
|---|---|
| `flags_key` | single-byte unsigned integer [DT_UI1] |
| `is_repeat` | single-byte unsigned integer [DT_UI1] -> Data Conversion to Boolean [DT_BOOL] |
| `dominant_post` | single-byte unsigned integer [DT_UI1] -> Data Conversion to Boolean [DT_BOOL] |
| `post_created` | single-byte unsigned integer [DT_UI1] -> Data Conversion to Boolean [DT_BOOL] |
| `media_known` | single-byte unsigned integer [DT_UI1] -> Data Conversion to Boolean [DT_BOOL] |
| `repeat_label` | Unicode string [DT_WSTR], OutputColumnWidth 20 |
| `dominant_label` | Unicode string [DT_WSTR], OutputColumnWidth 20 |
| `created_label` | Unicode string [DT_WSTR], OutputColumnWidth 20 |
| `media_label` | Unicode string [DT_WSTR], OutputColumnWidth 20 |

   - OK; back in the source editor, the new connection is selected. *Retain null values* ticked. **Columns** page: all 9 ticked; OK.
4. **Data Conversion:** double-click it. Untick the old user flags; tick `is_repeat`, `dominant_post`, `post_created`, `media_known`, each to **Boolean [DT_BOOL]**, with *Output Alias* `Copy of ...`. OK. If a red ✖ remains for an old column, open it once more and click OK.
5. **OLE DB Destination:** double-click it.
   - Table **`[Group_ID_21].[DIM_FLAGS_IS]`**, fast load, **Keep nulls** and **Table lock** ticked.
   - **Mappings**: `flags_key` -> `flags_key`; the four flags from their `Copy of ...` inputs; the four labels by name. Nothing may be `<ignore>`.
6. Test: right-click `DIM_FLAGS` -> *Execute Task* -> **16 rows**. The check constraint of the table refuses a row whose `flags_key` does not match its flags, so a green box also means the keys are right.

### A4. Run

**F5.** Expected row counts on the arrows:

| `DIM_DATE` | `DIM_TIME` | `DIM_EVENT_TYPE` | `DIM_CATEGORY` | `DIM_FLAGS` | `DIM_USER` | `DIM_POST` |
|---|---|---|---|---|---|---|
| 1,691 | 25 | 4 | 15 | 16 | 487,297 | 929,592 |

Then in SSMS run `Assignment7_check_dimensions.sql`:
- D1: 7 tables, `_IS` = `_python`, 0 rows only in one copy.
- D2 to D6: the v6 values (quarter and season keys, day parts, flags, linked accounts, Eastern creation keys). Every *bad* or *wrong* column is 0. The other expected values are in the comments.

---

## B. `Load_Facts.dtsx`

Only the `FACT_EVENTS` Data Flow changes, plus one variable.

**First, in SSMS, run `Assignment7_precheck.sql`** (a few minutes; it reads the server and the `_python` dimensions):
- **C1:** `before_dim` and `after_dim` are 0 for LI, RET and REP. The fact load looks up each event's Eastern day in `DIM_DATE`, so a day outside it would stop the load.
- **C6:** the exact-midnight events (729,844 in all), which get date and hour -1.
- **C7:** `cap_time` and `near_end_of_day` are 0. If either isn't, stop and look at those rows first: they'd be placeholders (L-01) that the midnight rule doesn't catch.

### B1. Source query: add the Eastern time

Double-click the **OLE DB Source** -> replace the *SQL command text* with the query below. The only new line is `event_time_et`. The chunk filter keeps its two `?`.

```sql
SELECT CAST(e.event_id AS BIGINT)          AS event_id,
       CAST(e.event_type AS NVARCHAR(5))   AS event_type,
       CAST(e.truth_id AS BIGINT)          AS truth_id,
       CAST(e.user_id AS BIGINT)           AS user_id,
       e.[timestamp]                       AS event_time,
       CAST(e.[timestamp] AT TIME ZONE 'UTC' AT TIME ZONE 'Eastern Standard Time'
            AS DATETIME2(3))               AS event_time_et,
       CAST(CASE WHEN e.user_id <> -1
                  AND ROW_NUMBER() OVER (PARTITION BY CAST(e.event_type AS NVARCHAR(5)), e.truth_id, e.user_id
                                         ORDER BY e.event_id) > 1
                 THEN 1 ELSE 0 END AS BIT) AS is_repeat_src
FROM ProjectAdditionalData2627.dbo.events e
WHERE e.truth_id >= ? AND e.truth_id < ?
```

- **Parameters...**: check that `Parameter0` is still `User::ChunkFrom` and `Parameter1` is still `User::ChunkTo`.
- **Columns** page: all seven are ticked (`event_time_et` is new). OK.

**Why this line is SQL:** SSIS expressions have no time-zone function. `'Eastern Standard Time'` is the Windows name of the New York zone, and it includes daylight saving. The server's times are read as UTC, as Assignment 4 does (L-07). This line is part of the documented SQL exception (L3).

### B2. The two post lookups

Double-click **"Post direct"** -> **Connection** page -> replace the SQL query with:

```sql
SELECT post_id, post_key, author_user_key, category_key, created_at, created_date_key, created_time_key,
       dominant_post, media_count, media_kb, media_kb_first_use
FROM Group_ID_21.DIM_POST_IS
```

**Columns** page: keep `truth_id` -> `post_id`; tick also **`created_date_key`** and **`created_time_key`**. OK.

Do the same on **"Kept post"**: same query, join `kept_id` -> `post_id`, tick the same two extra columns, output aliases unchanged.

### B3. Union All

Double-click **Union All**. Three new columns must each have both inputs filled, from the *mapped = false* and *mapped = true* branches:
- `event_time_et`
- `created_date_key`
- `created_time_key`

If a column is missing from the list, click the first empty row of *Output Column Name* and pick it. If a cell says `<ignore>`, pick the column of the same name. OK.

If it shows *mapping errors*, do as on 25 Nov: re-tick the lookup columns first, then rebuild the Union All lines.

### B4. Derived Column "date and hour"

Double-click it. Change three existing expressions and add two new lines. `from_post`, `event_time_f`, `is_repeat_f` and `dominant_f` come from the first Derived Column ("keys and flags"). `created_date_key`, `created_time_key` and `event_time_et` come through the Union All.

A new column cannot use another new column of the same box, so the midnight test is written out in each expression. Copy each expression from its block.

**Change** `date_usable` (it was `(DT_BOOL)1`):
```
from_post || !(DATEPART("hh",event_time_f) == 0 && DATEPART("mi",event_time_f) == 0 && DATEPART("ss",event_time_f) == 0 && DATEPART("ms",event_time_f) == 0)
```

**Change** `date_key`:
```
from_post ? created_date_key : ((DATEPART("hh",event_time_f) == 0 && DATEPART("mi",event_time_f) == 0 && DATEPART("ss",event_time_f) == 0 && DATEPART("ms",event_time_f) == 0) ? -1 : YEAR(event_time_et) * 10000 + MONTH(event_time_et) * 100 + DAY(event_time_et))
```

**Change** `time_key`:
```
from_post ? created_time_key : ((DATEPART("hh",event_time_f) == 0 && DATEPART("mi",event_time_f) == 0 && DATEPART("ss",event_time_f) == 0 && DATEPART("ms",event_time_f) == 0) ? -1 : DATEPART("hh",event_time_et))
```

`time_of_day_usable` **stays** as it is: `from_post || !(...the same midnight test...)`.

**Add** a new column `media_known` (*Derived Column*: add as new column):
```
!ISNULL(media_count)
```

**Add** a new column `flags_key` (add as new column):
```
(DT_UI1)((is_repeat_f ? 1 : 0) + (dominant_f ? 2 : 0) + ((event_type == "CR" && !is_repeat_f) ? 4 : 0) + (!ISNULL(media_count) ? 8 : 0))
```

What the rules do:
- **A creation event** (`from_post`) takes its post's Eastern date and hour from `DIM_POST`. That is the same rule as Assignment 4, where every creation carries its post's keys.
- **A like, retruth or reply stamped at exactly `00:00:00.000`** is a placeholder (L-01). It gets -1 for both keys and `date_usable` false.
- **Anything else** gets its Eastern date and hour.
- `event_time_f` stays the UTC time written to `event_time`, for tracing.

Data types: `date_key` and `time_key` stay **four-byte signed integer [DT_I4]**, `date_usable` and `media_known` **Boolean [DT_BOOL]**, `flags_key` **single-byte unsigned integer [DT_UI1]**. The editor sets them from the expression; check the *Data Type* column.

### B5. Destination

Double-click the **OLE DB Destination**. If it warns about new columns, answer *Yes*. In **Mappings**, add:

| Destination column | Input column |
|---|---|
| `flags_key` | `flags_key` |
| `media_known` | `media_known` |

All other mappings stay as they are (parts 2 and 3). Nothing may be `<ignore>`.

**Check constraints:** the box is ticked in the saved package, and it stays ticked. With it, the table checks the foreign keys and the `flags_key` rule while loading, and the last task checks them all again (`DECISIONS.md` L4). Part 2 of this guide (section 4.9) said to untick it; that line is corrected.

### B6. Variables

In the **Variables** window (*SSIS -> Variables*), set **`StartFrom` = `0`**. It was left at 600,000 from the restart of 24 Nov, and with it a full run would skip the first quarter of the posts. **Ctrl+S.**

### B7. Test, then the full load

1. **Short test:**
   - Set **`ChunkSize` = `2000`** and **`LastTruthId` = `2000`**: one chunk, the first 2,000 posts. **F5**, all green.
   - In SSMS, run the three queries below. The second and third must both return 0.
   ```sql
   SELECT TOP 5 event_id, event_time, date_key, time_key, date_usable, flags_key, media_known
   FROM Group_ID_21.FACT_EVENTS_IS ORDER BY event_id;
   -- creation events carry their post's Eastern date and hour (expect 0 rows)
   SELECT COUNT(*) FROM Group_ID_21.FACT_EVENTS_IS f JOIN Group_ID_21.DIM_POST_IS p ON p.post_key = f.post_key
   WHERE f.time_from_post = 1 AND (f.date_key <> p.created_date_key OR f.time_key <> p.created_time_key);
   -- every exact-midnight like, retruth or reply has date and hour -1 (expect 0 rows)
   SELECT COUNT(*) FROM Group_ID_21.FACT_EVENTS_IS
   WHERE time_from_post = 0 AND CAST(event_time AS TIME) = '00:00:00' AND (date_key <> -1 OR time_key <> -1);
   ```
2. **Full load:**
   - Set back **`ChunkSize` = `120000`**, **`LastTruthId` = `2400000`**, **`StartFrom` = `0`**.
   - Laptop plugged in, sleep off, VPN on.
   - **F5** and leave it. Last time it ran for several hours.
   - After a dropped link: Shift+F5, run `Assignment7_restart_point.sql`, set `StartFrom` to its value, F5 (part 2, section 7.5). Afterwards, set `StartFrom` back to 0 and save.
3. **Check:** run `Assignment7_check_facts.sql` and `Assignment7_assumption_checks.sql` (both updated for v6).
   - `check_facts`: F9 and F10 are the v6 rules. Every column is 0.
   - `assumption_checks`: C8 puts the unknown dates in the row `year = -1`; C9 and C10 give the busiest days and the week of Assignment 20 in Eastern time, for the report.
