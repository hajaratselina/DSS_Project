# Assignment 7: SSIS build guide, part 2 (the fact table)

How we built the package **`Load_Facts.dtsx`**, which fills `FACT_EVENTS_IS` from the server's full events table `ProjectAdditionalData2627.dbo.events` (39,457,587 events), redoing the event rules of Assignment 1 with SSIS components (`DECISIONS.md` D1, D4b, L2, L3, L4, L6). Part 1 (`Load_Dimensions.dtsx`) must have run first: the lookups read the `_IS` dimensions.

> **Version note (2 Dec):** written for schema v4 (23-24 Nov; section 7, the chunked load, from 24 Nov). The saved packages are this guide plus the changes in part 3 (schema v5) and part 4 (schema v6); where they differ, the later part wins.

Same basics as part 1 (section 0 there): Toolbox, double-click to edit, right-click -> *Execute Task* to test one box, **Shift+F5** to stop.

**What the package does, in plain words:**
1. Empty `FACT_EVENTS_IS`.
2. Load `post_id_map.csv` into memory (the 144,420 merged post ids of Assignment 1).
3. Read the events from the server and, for each one: find its event type. Find its post directly, or through the map. Find the acting user. Take the post's time for creation events; flag midnight times; flag repeats; write it.
4. Check every foreign key of the loaded table.

```
Control Flow:  [Empty FACT_EVENTS_IS] → [Cache post_id_map] → [FACT_EVENTS] → [Check foreign keys]

Data Flow FACT_EVENTS:
 OLE DB Source (server events)
   → Lookup: event type
   → Lookup: post (direct) ──match──────────────→ Derived Column "mapped = false" ─┐
            └─no match→ Lookup: post_id_map → Lookup: kept post → Derived Column "mapped = true" ─┤
                                                                                   Union All
   → Lookup: acting user → Derived Column "keys and flags" → Derived Column "date and hour" → OLE DB Destination
```

---

## 1. New package

Solution Explorer -> right-click **SSIS Packages** -> **New SSIS Package** -> rename it **`Load_Facts.dtsx`**. The `DW` connection (project connection) is already available.

## 2. Control Flow: four boxes

1. **Execute SQL Task** "Empty FACT_EVENTS_IS": Connection `DW`, SQLStatement:
   ```sql
   TRUNCATE TABLE Group_ID_21.FACT_EVENTS_IS;
   ```
   (`TRUNCATE` empties 39.5 million rows in a second; it is allowed because no other table points to the fact table.)
2. **Data Flow Task** "Cache post_id_map" (section 3).
3. **Data Flow Task** "FACT_EVENTS" (section 4).
4. **Execute SQL Task** "Check foreign keys": Connection `DW`, SQLStatement:
   ```sql
   ALTER TABLE Group_ID_21.FACT_EVENTS_IS WITH CHECK CHECK CONSTRAINT ALL;
   ```
   (The load skips the foreign-key check row by row to be fast, rule L4; this checks all of them at the end and fails if any key is wrong.)
5. Green arrows in this order: 1 -> 2 -> 3 -> 4.

## 3. Data Flow "Cache post_id_map"

The map is a CSV. A Lookup can only search a table or an in-memory *cache*, so this flow copies the CSV into a cache first.

1. Double-click "Cache post_id_map" -> Data Flow tab.
2. **Flat File Source** -> **New...** connection `post_id_map`: file `LDS-repo\cleaned\post_id_map.csv`, code page **65001**, text qualifier **`"`**, column names in the first row. **Advanced**: `old_id` **DT_I8**, `kept_id` **DT_I8**, `reason` **Unicode string [DT_WSTR]** width **100**. In the source editor tick **Retain null values** (one map row has no kept id: a corrupted source row; its events go to the unknown post).
3. Toolbox -> *Other Transforms* -> **Cache Transform**; blue arrow source -> Cache Transform; double-click it:
   - *Cache connection manager* -> **New...** -> name `post_id_map_cache`; leave *Use file cache* **unticked**.
   - **Columns** tab (in that same window): `old_id` -> **Index Position 1**; `kept_id` -> 0; `reason` -> 0. OK.
   - **Mappings**: `old_id` -> `old_id`, `kept_id` -> `kept_id`, `reason` -> `reason`. OK.
4. Test: right-click the task in the Control Flow -> *Execute Task* -> **144,420 rows**. Stop.

## 4. Data Flow "FACT_EVENTS"

### 4.1 Source: the server's events

**OLE DB Source** (Toolbox -> *Other Sources*) -> double-click:
- Connection `DW`; *Data access mode* **SQL command**; *SQL command text*:
  ```sql
  SELECT CAST(e.event_id AS BIGINT)          AS event_id,
         CAST(e.event_type AS NVARCHAR(5))   AS event_type,
         CAST(e.truth_id AS BIGINT)          AS truth_id,
         CAST(e.user_id AS BIGINT)           AS user_id,
         e.[timestamp]                       AS event_time,
         CAST(CASE WHEN e.user_id <> -1
                    AND ROW_NUMBER() OVER (PARTITION BY CAST(e.event_type AS NVARCHAR(5)), e.truth_id, e.user_id
                                           ORDER BY e.event_id) > 1
                   THEN 1 ELSE 0 END AS BIT) AS is_repeat_src
  FROM ProjectAdditionalData2627.dbo.events e
  WHERE e.event_id <= 200000   -- TEST RUN ONLY: delete this line for the full load
  ```
  The query only selects the five columns, gives them the types the lookups need (`event_type` is a `text` column on the server, which can be neither compared nor grouped), and numbers the repeats: **the one SQL exception of rule L3** (a Sort or Aggregate on 39.5 million rows in SSIS would hold every row in memory).
- **Columns** page: all six ticked -> OK.

### 4.2 Lookup: event type

**Lookup** (Toolbox -> *Common*) -> blue arrow from the source -> double-click:
- **General**: *Full cache*; connection type *OLE DB*; *Specify how to handle rows with no matching entries*: **Fail component** (all four types exist).
- **Connection**: `DW`; **Use results of an SQL query**: `SELECT event_type_key, event_type_code FROM Group_ID_21.DIM_EVENT_TYPE_IS`
- **Columns**: drag `event_type` (left) onto `event_type_code` (right) -> a line; tick **`event_type_key`** on the right (it is added to the rows).

### 4.3 Lookup: post, directly

**Lookup** "Post direct" -> arrow from the event-type Lookup (choose **Lookup Match Output** when asked) -> double-click:
- **General**: *Full cache*; **Redirect rows to no match output**.
- **Connection**: `DW`; SQL query: `SELECT post_id, post_key, author_user_key, created_at, dominant_post FROM Group_ID_21.DIM_POST_IS`
- **Columns**: `truth_id` -> `post_id`; tick `post_key`, `author_user_key`, `created_at`, `dominant_post`.

Its **match** output: **Derived Column** "mapped = false" (Toolbox -> *Common*) -> *Derived Column Name* `mapped`, *Expression* `(DT_BOOL)0` (*Add as new column*).

### 4.4 The merged ids: through `post_id_map`

From "Post direct", drag the **second arrow** (it asks: choose **Lookup No Match Output**) to a new **Lookup** "post_id_map":
- **General**: *Full cache*; connection type **Cache connection manager**; no match: **Ignore failure**.
- **Connection**: `post_id_map_cache`.
- **Columns**: `truth_id` -> `old_id`; tick `kept_id`.

Then **Lookup** "Kept post" (arrow from "post_id_map", match output):
- **General**: *Full cache*, OLE DB, no match: **Ignore failure** (the one id without a kept id -> unknown post).
- **Connection**: `DW`; the same SQL query as "Post direct".
- **Columns**: `kept_id` -> `post_id`; tick `post_key`, `author_user_key`, `created_at`, `dominant_post`. In the lower grid keep the **output alias** of each exactly as the name (`post_key`, ...), so they line up with the other branch.

Then **Derived Column** "mapped = true": `mapped` = `(DT_BOOL)1`.

### 4.5 Union All

**Union All** (Toolbox -> *Common*): arrows from both Derived Columns ("mapped = false" and "mapped = true"). Double-click: every output column must have both inputs filled (`event_id`, `event_type`, `truth_id`, `user_id`, `event_time`, `is_repeat_src`, `event_type_key`, `post_key`, `author_user_key`, `created_at`, `dominant_post`, `mapped`). Columns only one side has (e.g. `kept_id`) can be deleted from the list (select the row -> Delete).

### 4.6 Lookup: acting user

**Lookup** "Actor" (arrow from Union All):
- **General**: *Full cache*; no match: **Ignore failure** (`user_id = -1` is not a user: it gets the unknown user below).
- **Connection**: `DW`; SQL query: `SELECT user_id, user_key AS actor_user_key FROM Group_ID_21.DIM_USER_IS WHERE user_id IS NOT NULL`
- **Columns**: `user_id` -> `user_id`; tick `actor_user_key`.

### 4.7 Derived Column "keys and flags"

**Derived Column** (arrow from "Actor"). One line per row of the table below (*Derived Column*: **Add as new column**; type the name and the expression; the data type fills in itself):

| Derived Column Name | Expression | Meaning |
|---|---|---|
| `event_key` | `event_id` | a copy of the id for the key column (a destination can use each input column only once) |
| `post_key_f` | `ISNULL(post_key) ? -1 : post_key` | post not found -> unknown post |
| `author_f` | `ISNULL(author_user_key) ? -1 : author_user_key` | |
| `actor_f` | `ISNULL(actor_user_key) ? -1 : actor_user_key` | user -1 -> unknown user |
| `dominant_f` | `ISNULL(dominant_post) ? (DT_BOOL)0 : dominant_post` | |
| `from_post` | `event_type == "CR" && !ISNULL(created_at)` | creation events take their post's time (D1) |
| `event_time_f` | `(event_type == "CR" && !ISNULL(created_at)) ? created_at : (DT_DBTIMESTAMP2,3)event_time` | the time used for date and hour |
| `is_repeat_f` | `(event_type == "CR" && mapped) ? (DT_BOOL)1 : is_repeat_src` | second creation of a merged post = repeat (L2) |

### 4.8 Derived Column "date and hour"

A second **Derived Column** (it needs `event_time_f` from the first):

| Derived Column Name | Expression |
|---|---|
| `date_key` | `YEAR(event_time_f) * 10000 + MONTH(event_time_f) * 100 + DAY(event_time_f)` |
| `time_of_day_usable` | `from_post \|\| !(DATEPART("hh",event_time_f) == 0 && DATEPART("mi",event_time_f) == 0 && DATEPART("ss",event_time_f) == 0 && DATEPART("ms",event_time_f) == 0)` |
| `time_key` | `(from_post \|\| !(DATEPART("hh",event_time_f) == 0 && DATEPART("mi",event_time_f) == 0 && DATEPART("ss",event_time_f) == 0 && DATEPART("ms",event_time_f) == 0)) ? DATEPART("hh",event_time_f) : -1` |
| `date_usable` | `(DT_BOOL)1` |

(In the editor type `||` without the backslash. Exact midnight = a date-only event: date kept, hour unknown, D1. Every server date lies in the date dimension: pre-check of 23 Nov.)

### 4.9 Destination

**OLE DB Destination** (arrow from "date and hour"):
- Connection `DW`; **Table or view - fast load**; table `[Group_ID_21].[FACT_EVENTS_IS]`.
- Tick **Keep nulls** and **Table lock**. **Check constraints** stays ticked, as in the saved package: the keys (and, since v6, the `flags_key` rule) are checked while loading and all again at the end, section 2 step 4 (`DECISIONS.md` L4; this line said *untick* until 28 Nov); *Rows per batch* `100000`; *Maximum insert commit size* `100000`.
- **Mappings** (Input -> Destination):

| Destination column | Input column |
|---|---|
| `event_key` | `event_key` (the copy of `event_id` made in 4.7: the server's id is unique, so it is also the key) |
| `event_id` | `event_id` |
| `event_type_key` | `event_type_key` |
| `post_key` | `post_key_f` |
| `actor_user_key` | `actor_f` |
| `author_user_key` | `author_f` |
| `date_key` | `date_key` |
| `time_key` | `time_key` |
| `event_time` | `event_time_f` |
| `is_repeat` | `is_repeat_f` |
| `date_usable` | `date_usable` |
| `time_of_day_usable` | `time_of_day_usable` |
| `time_from_post` | `from_post` |
| `dominant_post` | `dominant_f` |

## 5. Test run, then the full load

1. **Test** with the `WHERE e.event_id <= 200000` line in the source: run the whole package (**F5**). The FACT_EVENTS arrows show 200,000 rows reaching the destination; all four boxes green.
2. **Full load:** open the OLE DB Source, **delete the `WHERE ...` line**, OK, **F5**. 39.5 million rows go from the server through your laptop and back over the VPN: expect **one to several hours**; leave the laptop on, plugged in, VPN connected, sleep off. The Data Flow shows the row counts growing.
3. Stop debugging, **Save All**.

## 6. Check

Run `Assignment7_check_facts.sql` in SSMS. Expected: 39,457,587 events (= the server); per type `LI` 25,345,226, `RET` 9,763,673, `REP` 3,313,991, `CR` 1,034,697; unknown actor 5,764,842; unknown hour 729,844; creation events flagged as repeats 144,420; every event joins to its dimensions.


---

## 7. The full load in chunks (after the first attempt of 24 Nov)

**Why:** the first full load stopped after 1,026,585 rows with *Communication link failure / TCP Provider: An existing connection was forcibly closed by the remote host*: the VPN or the server cut a connection that had been open for about 25 minutes. One query streaming 39.5 million rows is too long for this network. The package now loads the events **post by post in 20 chunks** (by the server's `truth_id`, about 2 million events each, 10-20 minutes per chunk), each chunk deleting and reloading only its own rows. If the link drops again, you restart from the chunk that failed. The chunks already loaded stay.

**Why by `truth_id`:** a repeat is the same (type, post, user), so all events of one post must be in the same chunk for `ROW_NUMBER` to number them right. Cutting by `truth_id` keeps every post whole. Cutting by `event_id` would not.

### 7.1 Variables

Control Flow tab -> click the empty canvas -> menu **Extensions -> SSIS -> Variables** (or right-click the canvas -> *Variables*). Add with the *Add Variable* button (first icon), *Scope* `Load_Facts`:

| Name | Data type | Value | Expression |
|---|---|---|---|
| `StartFrom` | Int32 | `0` | |
| `ChunkSize` | Int32 | `120000` | |
| `LastTruthId` | Int32 | `2400000` | |
| `ChunkFrom` | Int32 | `0` | |
| `ChunkTo` | Int32 | `0` | `@[User::ChunkFrom] + @[User::ChunkSize]` |

For `ChunkTo`: select its row, then in the **Properties** window (F4) set **EvaluateAsExpression = True** and type the expression in **Expression**. (`LastTruthId` is above the largest server `truth_id`, 2,383,524.)

### 7.2 Control Flow

1. **Delete** the box *Empty FACT_EVENTS_IS* (select -> Delete): each chunk now empties its own rows.
2. From the Toolbox (*Containers*) drag a **For Loop Container**; name it `Chunks`. Double-click it:
   - *InitExpression*: `@[User::ChunkFrom] = @[User::StartFrom]`
   - *EvalExpression*: `@[User::ChunkFrom] < @[User::LastTruthId]`
   - *AssignExpression*: `@[User::ChunkFrom] = @[User::ChunkFrom] + @[User::ChunkSize]`
3. **Drag the `FACT_EVENTS` Data Flow Task into the loop** (drop it inside the container's frame).
4. Inside the loop, above it, add an **Execute SQL Task** "Delete chunk": Connection `DW`, SQLStatement:
   ```sql
   DELETE f
   FROM Group_ID_21.FACT_EVENTS_IS f
   JOIN ProjectAdditionalData2627.dbo.events e ON e.event_id = f.event_id
   WHERE e.truth_id >= ? AND e.truth_id < ?;
   ```
   **Parameter Mapping** page -> *Add* twice: `User::ChunkFrom`, Direction Input, Data Type **LONG**, Parameter Name **0**; `User::ChunkTo`, Input, **LONG**, Parameter Name **1**. Green arrow *Delete chunk* -> `FACT_EVENTS`.
5. Order: `Cache post_id_map` -> (green arrow) -> the **loop** `Chunks` -> (green arrow) -> `Check foreign keys`.

### 7.3 The source query of `FACT_EVENTS`

Double-click the **OLE DB Source** and replace the last line (`FROM ...` and `WHERE ...`) so the query ends:
```sql
  FROM ProjectAdditionalData2627.dbo.events e
  WHERE e.truth_id >= ? AND e.truth_id < ?
```
Then click **Parameters...**: `Parameter0` -> `User::ChunkFrom`, `Parameter1` -> `User::ChunkTo` (Input) -> OK -> OK. (The `WHERE` runs before `ROW_NUMBER`, so the repeats are numbered within the chunk, which holds whole posts.)

### 7.4 Faster over the VPN

- **Data Flow** `FACT_EVENTS`: click its empty canvas -> **Properties** (F4): `DefaultBufferMaxRows` = `100000`, `AutoAdjustBufferSize` = `True`.
- **Connection `DW`**: Solution Explorer -> Connection Managers -> double-click `DW` -> **All** -> `Packet Size` = `32767` -> OK.

### 7.5 Run, and restart after a failure

1. **F5.** The loop runs 20 times. Each round shows *Delete chunk* and `FACT_EVENTS` turning green. The arrow counts restart in every round. The 1,026,585 rows of the failed attempt are removed by the first chunks' deletes.
2. **If it fails** in the middle (red box): Shift+F5, then in SSMS run `Assignment7_restart_point.sql`: it gives the `restart_from` value. Set the variable **`StartFrom`** to that number and press F5 again: the loop starts at that chunk, deletes its partial rows and goes on. Set `StartFrom` back to `0` afterwards.
3. When everything is green: *Check foreign keys* has also run. Then `Assignment7_check_facts.sql` (section 6).
