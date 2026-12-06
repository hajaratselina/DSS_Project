# Assignment 14 · The data cube (SSAS)

**The project text:** build a data cube on the data warehouse, with the dimensions, hierarchies and measures needed to answer the MDX queries of Assignments 15–21.

**Our cube:** `TruthSocial` in the SSAS database `Group_ID_21_Cube`, built on the server's tables (`_IS`). One measure group on the fact table of the events, six dimensions, and the user dimension in two roles: the user who acts (likes, retruths, replies) and the author of the post.

## Why it is built this way
- **The queries decide the dimensions.** Assignments 15–21 count events by time (day, month, quarter, season, hour, part of day), by event type, by category, by user and by the event flags. Every one of these is a key on `FACT_EVENTS_IS`, so the cube needs only the fact table and the dimensions it points to.
- **No post dimension** (`DECISIONS.md` W16): no query groups by single post, and a dimension with one member per post (890,277 on the server) would make processing slow for nothing. The category, the author and the flags are on the fact itself, so no query needs the post.
- **The hierarchies follow the schema** (Assignment 3): `quarter_key` and `season_key` are unique across years (L-08), so a quarter or a season of 2022 is never merged with the same one of 2024; `part_of_day` nests in `day_night` (L-03).
- **The user in two roles:** the fact has `actor_user_key` and `author_user_key`, both pointing to `DIM_USER_IS`. One dimension, used twice, answers both "who likes" and "whose posts are liked" (as in Assignment 12).

## How we read it
- **Source:** the server's warehouse, `Group_ID_21_DB`, schema `Group_ID_21`, tables ending in `_IS` (clarification sheet: Assignments 7–21 use only the server's events).
- **Unknown members** (W11): the rows with key −1 in every dimension (unknown user, date, hour, category) are ordinary members, shown as "Unknown" (LDS guide 11.3). No foreign key is NULL, so every event is counted.
- **Likes, retruths and replies** are `Events` sliced by `Event Type` (D3). There is no separate measure per type.
- **Counted creations:** a post is counted once, on its creation event that is not a repeat (`Flags` > `Created` = "Post creation"). `Event Type` = creation counts every creation event, repeats included.
- **Repeats** (D4b): `Flags` > `Repeat` separates first-time events from repeated ones, so every result can be given with and without repeats.
- **Retruths with copied counters** (L-13) cannot be separated in the cube: the flag `has_copied_counters` is on `DIM_POST`, which the cube leaves out. Queries that need it say so.

## Files

| File | What it is |
|---|---|
| `Assignment14_SSAS/` | the SSAS project (`Group_ID_21_Cube.slnx`): the data source `DW.ds`, the data source view `DW_IS.dsv`, six dimensions (`.dim`), the cube `TruthSocial.cube` and its partition |
| `Assignment14_check.mdx` | read-only: the cube's totals against Assignments 12 and 13 (C1–C3) |

## The cube

**Data source view `DW_IS`:** `FACT_EVENTS_IS` and six dimension tables (`DIM_DATE_IS`, `DIM_TIME_IS`, `DIM_EVENT_TYPE_IS`, `DIM_CATEGORY_IS`, `DIM_FLAGS_IS`, `DIM_USER_IS`). Seven relationships: five match by column name, the two to `DIM_USER_IS` (actor, author) are drawn by hand. Named calculations (computed by the view, the tables are unchanged):

| Table | Named calculation | Expression |
|---|---|---|
| `DIM_USER_IS` | `account_key` | `COALESCE(same_account_as, user_id, -1)`: twin and shared accounts count as one (L-10) |
| `DIM_USER_IS` | `display_name` | "Unknown" for user −1, "user" + id for the 19 users without a name (W5), else the username |
| `DIM_DATE_IS` | `quarter_label` | year + " Q" + quarter, e.g. 2022 Q3 |
| `DIM_DATE_IS` | `month_label` | month name + year, e.g. September 2022 |
| `DIM_DATE_IS` | `season_label` | season + season year, e.g. Winter 2023 |

**Dimensions:**

| Dimension | Attributes (key → name) | Hierarchies |
|---|---|---|
| Date (type Time) | Day (`date_key` → `full_date`), Month (`month_key` → `month_label`), Quarter (`quarter_key` → `quarter_label`), Year, Season (`season_key` → `season_label`), Season Year | **Calendar:** Year → Quarter → Month → Day; **Seasons:** Season Year → Season → Day |
| Time | Hour (`time_key` → `hour_label`), Part Of Day, Day Night | **Day part:** Day Night → Part Of Day → Hour (rigid relationships) |
| Event Type | Event Type (`event_type_key` → `event_type_name`) | |
| Category | Category (`category_key` → `category_name`), Category Kind | |
| Flags | Repeat, Dominant, Created, Media (each flag → its label); the key `flags_key` is hidden | |
| User, as **Actor** and **Author** | User (`user_key` → `display_name`), Account (`account_key`), Is Profiled | |

Attribute relationships follow the hierarchies (Day → Month → Quarter → Year, Day → Season → Season Year, Hour → Part Of Day → Day Night), so SSAS can aggregate along them. Every attribute stays visible on its own as well, so the MDX queries can use `[Time].[Part Of Day]` or `[Date].[Month]` directly.

**Measures** (measure group `FACT_EVENTS_IS`):

| Measure | Aggregation | What it is |
|---|---|---|
| `Events` | Count | the events (rows of the fact) |
| `Media Count` | Sum | media files, on the counted creation of a post (else 0) |
| `Media Kb` | Sum | media size in KB, on the counted creation |
| `Media Kb First Use` | Sum | media size in KB the first time a file is used |

The media measures are known only for the 2022 truths posts (`Flags` > `Media` = "Media known", L-02).

## Running it
1. Pull, close Visual Studio, then open `Assignment14_SSAS/Group_ID_21_Cube.slnx` (Analysis Services projects extension).
2. **Password:** the repository holds none, nor the user name. Double-click `DW.ds` > Edit: server `131.114.50.57`, SQL Server Authentication, user `Group_ID_21`, the password (tick Save my password), database `Group_ID_21_DB`. Test Connection, OK. Impersonation: Use the service account.
3. **Deployment target** (project > Properties > Deployment): server `http://131.114.50.57/olap/msmdpump.dll`, database `Group_ID_21_Cube`. The course's SSAS server is reached over HTTP; the IP alone (port 2383, Windows login) refuses the connection.
4. Right-click the project > Deploy. It builds, deploys and processes the cube: about 3.5 minutes over the VPN, with a delay of about 30 seconds at each deploy and process (course slides).
5. **To query it:** SSMS > Connect > Analysis Services, server `http://131.114.50.57/olap/msmdpump.dll`, Windows Authentication. New Query > MDX, database `Group_ID_21_Cube`. Run `Assignment14_check.mdx` one check at a time (select it, F5).
6. **Before committing:** do not add the `.user` files or the `bin`/`obj` folders; check that `DW.ds` has `Password=` with nothing after it.

## Results

Deployed and processed on 6 Dec. **Every total equals the earlier results** (`Assignment14_check.mdx`):

| Check | Cube | Earlier result |
|---|---:|---|
| C1 · all events | 39,457,587 | every row of `FACT_EVENTS_IS` |
| C1 · likes | 25,345,226 | Assignment 13, C1 |
| C1 · retruths | 9,763,673 | Assignment 13, C1 |
| C1 · replies | 3,313,991 | Assignment 13, C1 |
| C1 · creation events | 1,034,697 | repeats included; the four types add up to the total |
| C2 · counted post creations | 890,277 | the posts of Assignments 12 and 13 |
| C3 · likes on realDonaldTrump's posts | 4,137,965 | Assignment 12, `big_accounts_IS.csv` |

C3 also gives 1,262 creation events on Trump's posts against Assignment 12's 1,261 posts: one creation is a repeat, so it is an event but not a counted post (as C1 against C2).

## Notes for the report
- **Naming** (course slides): the SSAS project and database carry the group's account, `Group_ID_21_Cube`, as the other groups' cubes on the server.
- **The provider:** the data source uses the .NET SqlClient provider. The project refused the newest OLE DB driver ("the specified provider is not supported"); the build suggests OLE DB for speed, which matters only for processing time, not for the result.
- **Build warnings left on purpose:** "create hierarchies" on Category, Flags and User (they have no natural levels) and "avoid visible attribute hierarchies" on Date and Time (the MDX queries use the attributes directly). They are best-practice hints, not errors.
- **No post dimension and no copied-counters flag in the cube** (W16, L-13): results that need single posts or the retruths with copied counters stay with the SSIS queries (Assignments 9–13).
