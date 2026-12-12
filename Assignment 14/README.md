# Assignment 14: The data cube (SSAS)

**The project text:** build a data cube on the data warehouse, with the dimensions, hierarchies and measures needed to answer the MDX queries of Assignments 15-21.

**Our cube:** `TruthSocial` in the SSAS database `Group_ID_21_Cube`, built on the server's tables (`_IS`). One measure group on the fact table of the events, six dimensions, and the user dimension in two roles: the user who acts (likes, retruths, replies) and the author of the post. Diandra built it (6 Dec); we reviewed it on 6-7 Dec and redeployed it on 7 Dec (L-20), with these fixes: account names, *Unknown* labels, the parts of the day in time order, the database ID of the course's set-up, a Posts measure and the calculated measures.

**In short:** the hierarchies Calendar, Seasons and Day part serve Assignments 15-21; the measures are Events, Posts and Media KB (each use and each file once), with calculated likes, retruths, replies and engagement. All ten checks give the same numbers in the cube and in SQL.

## Why we built it this way
- **The queries decide the dimensions.** Assignments 15-21 count events by time (day, month, quarter, season, hour, part of day), by event type, by category, by user and by the event flags. Every one of these is a key on `FACT_EVENTS_IS`, so the cube only needs the fact table and the dimensions it points to.
- **No post dimension** (`DECISIONS.md` W16): no query groups by single post, and a dimension with one member per post (890,277 on the server) would just make processing slow. The category, the author and the flags are on the fact itself, so no query needs the post anyway.
- **The hierarchies follow the schema** (Assignment 3): `quarter_key` and `season_key` are unique across years (L-08), so a quarter or a season of 2022 is never merged with the same one of 2024; `part_of_day` nests in `day_night` (L-03).
- **The user in two roles:** the fact has `actor_user_key` and `author_user_key`, both pointing to `DIM_USER_IS`. One dimension, used twice, answers both "who likes" and "whose posts are liked" (as in Assignment 12).

## How we read it
- **Source:** the server's warehouse, `Group_ID_21_DB`, schema `Group_ID_21`, tables ending in `_IS` (clarification sheet: Assignments 7-21 use only the server's events).
- **Unknown members** (W11): the rows with key -1 (unknown user, date, hour, category) are ordinary members, shown as "Unknown" (LDS guide 11.3). No foreign key is NULL, so every event is counted.
- **Likes, retruths and replies** are `Events` of one event type (D3). The calculated measures `Likes`, `Retruths`, `Replies` and `Creations` fix that type themselves, so a query doesn't have to slice by `Event Type` (put them beside `[Event Type]` on an axis and every row shows the same number: use `Events` there).
- **Counted creations:** a post is counted once, on its creation event that is not a repeat. The `Posts` measure sums `post_created` (L2); `Flags` > `Created` = "Post creation" gives the same number as a slice. `Creations` (event type CR) counts every creation event, repeats included.
- **Repeats** (D4b): `Flags` > `Repeat` separates first-time events from repeated ones, so every result can be given with and without repeats.
- **Retruths with copied counters** (L-13) can't be separated in the cube: the flag `has_copied_counters` is on `DIM_POST`, which the cube leaves out. Queries that need it say so.

## Files

| File | What it is |
|---|---|
| `Assignment14_SSAS/` | the SSAS project (`Group_ID_21_Cube.slnx`): the data source `DW.ds`, the data source view `DW_IS.dsv`, six dimensions (`.dim`), the cube `TruthSocial.cube` and its partition |
| `Assignment14_check.mdx` | read-only: the cube's numbers (C1-C10): totals against Assignments 12-13, and by year, category, season, account, part of the day, plus the member counts |
| `Assignment14_check.sql` | read-only: the same C1-C10 in plain SQL on the `_IS` tables; each must match its MDX twin |

## The cube

**Data source view `DW_IS`:** `FACT_EVENTS_IS` and six dimension tables (`DIM_DATE_IS`, `DIM_TIME_IS`, `DIM_EVENT_TYPE_IS`, `DIM_CATEGORY_IS`, `DIM_FLAGS_IS`, `DIM_USER_IS`). Seven relationships: five match by column name, the two to `DIM_USER_IS` (actor, author) are drawn by hand. Named calculations (computed by the view, the tables are unchanged):

| Table | Named calculation | Expression |
|---|---|---|
| `DIM_USER_IS` | `account_key` | `COALESCE(same_account_as, user_id, -1)`: twin and shared accounts count as one (L-10) |
| `DIM_USER_IS` | `account_name` | the account's username (the same for every id of an account), "user" + id when empty, "Unknown" for user -1: the Account members' names (A15) |
| `DIM_USER_IS` | `display_name` | "Unknown" for user -1, "user" + id for the 19 users without a name (W5), else the username |
| `DIM_DATE_IS` | `quarter_label` | year + " Q" + quarter, e.g. 2022 Q3; "Unknown" for the -1 row |
| `DIM_DATE_IS` | `month_label` | month name + year, e.g. September 2022; "Unknown" for -1 |
| `DIM_DATE_IS` | `season_label` | season + season year, e.g. Winter 2023 (December 2022 - February 2023); "Unknown" for -1 |
| `DIM_DATE_IS` | `date_label`, `year_label`, `season_year_label` | the day as YYYY-MM-DD, the year, the season year; "Unknown" for -1 (instead of 1900-01-01 and -1) |
| `DIM_TIME_IS` | `part_of_day_key`, `day_night_key` | sort keys: Morning 1, Afternoon 2, Evening 3, Night 4; Day 1, Night 2 (the parts of the day in time order, not alphabetical) |
| `FACT_EVENTS_IS` | `post_created_n` | `CAST(post_created AS INT)`: a bit column cannot be summed, so the `Posts` measure sums this |

**Dimensions:**

| Dimension | Attributes (key -> name) | Hierarchies |
|---|---|---|
| Date (type Time) | Day (`date_key` -> `date_label`), Month (`month_key` -> `month_label`), Quarter (`quarter_key` -> `quarter_label`), Year (`year` -> `year_label`), Season (`season_key` -> `season_label`), Season Year (`season_year` -> `season_year_label`) | **Calendar:** Year -> Quarter -> Month -> Day; **Seasons:** Season Year -> Season -> Day |
| Time | Hour (`time_key` -> `hour_label`), Part Of Day (`part_of_day_key` -> `part_of_day`), Day Night (`day_night_key` -> `day_night`) | **Day part:** Day Night -> Part Of Day -> Hour (rigid relationships) |
| Event Type | Event Type (`event_type_key` -> `event_type_name`) | |
| Category | Category (`category_key` -> `category_name`), Category Kind | |
| Flags | Repeat, Dominant, Created, Media (each flag -> its label); the key `flags_key` is hidden | |
| User, as **Actor** and **Author** | User (`user_key` -> `display_name`), Account (`account_key` -> `account_name`), Is Profiled | |

We left every attribute's *Type* as *Regular*, as the course slides advise (slide 9). The Date dimension itself has type Time (slide 8). Attribute relationships follow the hierarchies (Day -> Month -> Quarter -> Year, Day -> Season -> Season Year, Hour -> Part Of Day -> Day Night), so SSAS can aggregate along them. Every attribute also stays visible on its own, so the MDX queries can use `[Time].[Part Of Day]` or `[Date].[Month]` directly.

**Measures** (measure group `Events`, on `FACT_EVENTS_IS`):

| Measure | Aggregation | What it is |
|---|---|---|
| `Events` | Count | the events (rows of the fact) |
| `Media Count` | Sum | media files, on the counted creation of a post (else 0) |
| `Media KB` | Sum | media size in KB, on the counted creation |
| `Media KB First Use` | Sum | media size in KB the first time a file is used |
| `Posts` | Sum | counted post creations (`post_created_n`, L2): 890,277 |

**Calculated measures** (Calculations tab, MDX script; defined once so every query and dashboard uses the same definition):

| Measure | Definition |
|---|---|
| `Creations`, `Likes`, `Retruths`, `Replies` | `([Measures].[Events], [Event Type].[Event Type].&[1...4])` |
| `Engagement` | Likes + Retruths + Replies (Assignment 13) |
| `Likes per Post` | Likes / Posts, empty without posts (Assignment 10) |
| `Media GB`, `Media GB First Use` | Media KB / 1,048,576 (1 GB = 1024² KB, as in W8) |

The media measures are known only for the 2022 truths posts (`Flags` > `Media` = "Media known", L-02).

## Running it
1. Pull, close Visual Studio, then open `Assignment14_SSAS/Group_ID_21_Cube.slnx` (Analysis Services projects extension).
2. **Password:** the repository holds neither the password nor the user name. Double-click `DW.ds` > Edit: server `131.114.50.57`, SQL Server Authentication, user `Group_ID_21`, the password (tick Save my password), database `Group_ID_21_DB`. Test Connection, OK. Impersonation: Use the service account.
3. **Deployment target** (project > Properties > Deployment): server `http://131.114.50.57/olap/msmdpump.dll`, database `Group_ID_21_Cube`. The course's SSAS server is reached over HTTP. The IP alone (port 2383, Windows login) refuses the connection. These settings live in the `.user` file, which isn't committed, so each of us sets them once.
   - **The database ID** (`Assignment14_SSAS.database`) is `Group_ID_21_Cube`, as the course's set-up asks (the ID, not only the name, carries the account). The first deployment (6 Dec) used the ID `Assignment14_SSAS`. In SSMS, open the server's Databases folder and check each of our databases (right-click > Properties > ID). If one has the ID `Assignment14_SSAS`, whatever its name, delete it first (right-click > Delete > OK): otherwise the deployment either stops because the name is taken or leaves two copies of the cube. Deleting only removes the deployed copy, and the next step rebuilds it.
4. Right-click the project > Deploy. It builds, deploys and processes the cube: about 3.5 minutes over the VPN, with a delay of about 30 seconds at each deploy and process (course slides).
5. **To query it:** SSMS > Connect > Analysis Services, server `http://131.114.50.57/olap/msmdpump.dll`, Windows Authentication. New Query > MDX, database `Group_ID_21_Cube`. Run `Assignment14_check.mdx` one check at a time (select it, F5), and `Assignment14_check.sql` on the database engine (`131.114.50.57`, `Group_ID_21_DB`): each C must give the same numbers in both.
6. **Before committing:** deploying makes Visual Studio rewrite `DW.ds` and `Group_ID_21_Cube.dwproj` (it adds `Persist Security Info=True` and a new internal id, no password): undo both with `git restore "Assignment 14/Assignment14_SSAS/DW.ds" "Assignment 14/Assignment14_SSAS/Group_ID_21_Cube.dwproj"`. Don't add the `.user` files or the `bin`/`obj`/`.vs` folders (they're git-ignored). Check that `DW.ds` has `Password=` with nothing after it.

## Results

**First deployment** (Diandra, 6 Dec, before the review). **Every total matches the earlier results** (`Assignment14_check.mdx`, C1-C3):

| Check | Cube | Earlier result |
|---|---:|---|
| C1: all events | 39,457,587 | every row of `FACT_EVENTS_IS` |
| C1: likes | 25,345,226 | Assignment 13, C1 |
| C1: retruths | 9,763,673 | Assignment 13, C1 |
| C1: replies | 3,313,991 | Assignment 13, C1 |
| C1: creation events | 1,034,697 | repeats included; the four types add up to the total |
| C2: counted post creations | 890,277 | the posts of Assignments 12 and 13 |
| C3: likes on realDonaldTrump's posts | 4,137,965 | Assignment 12, `big_accounts_IS.csv` |

C3 also gives 1,262 creation events on Trump's posts against Assignment 12's 1,261 posts: one creation is a repeat, so it's an event but not a counted post (as C1 against C2).

**After the review** (redeployed with the fixes, 7 Dec). **All ten checks give the same numbers in the cube (`Assignment14_check.mdx`) and in SQL (`Assignment14_check.sql`):**

| Check | Cube = SQL |
|---|---|
| C1: events by type | 39,457,587: 1,034,697 creations, 25,345,226 likes, 9,763,673 retruths, 3,313,991 replies |
| C2: counted post creations | 890,277 (Posts measure and `Flags` > `Created` slice); 38,567,310 other events |
| C3: realDonaldTrump's posts | 5,980,966 events: 4,137,965 likes, 1,464,847 retruths, 376,892 replies, 1,262 creation events; 1,261 posts |
| C4: every measure | Engagement 38,422,890; Likes per Post 28.47; Media Count 154,849; Media KB 75,713,536 (72.21 GB); Media KB First Use 54,338,864 (51.82 GB) |
| C5: by year | Unknown 729,844 events (425,001 likes); 2022 35,064,112 (761,250 posts; all the media); 2023 202,295 (12,740 posts); 2024 3,461,336 (116,287 posts) |
| C6: events by category and year | 57 cells, every one equal; one event of 2022 has the unknown category |
| C7: likes by season and category | 182 cells, every one equal; they add up to the 25,345,226 likes |
| C8: top 10 accounts, September 2022 | Unknown 1,259,025, TUBA1956 551,780, realDonaldTrump 386,076, ... MichaelDC519 120,413; month total 8,480,226 |
| C9: part of the day, repeats | Unknown 729,844, Morning 6,454,838, Afternoon 6,619,231, Evening 6,806,097, Night 18,847,577; first time 20,634,245, repeat 18,823,342 |
| C10: members | 1,691 days, 25 hours (with Unknown), 487,297 users in 487,171 accounts, 15 categories, 4 event types (SQL: 16 flag combinations) |

You can see the review's fixes in the results: accounts carry their usernames, every -1 member reads "Unknown", and the parts of the day come in time order. Categories are listed alphabetically in the cube (by key in SQL). The numbers are the same.

## Notes for the report
- **Naming** (course slides): the SSAS project and database carry the group's account, `Group_ID_21_Cube`.
- **The provider:** the data source uses the .NET SqlClient provider. The project refused the newest OLE DB driver ("the specified provider is not supported"). The build suggests OLE DB for speed, but that only affects processing time, not the result.
- **Build warnings left on purpose:** "create hierarchies" on Category, Flags and User (they have no natural levels) and "avoid visible attribute hierarchies" on Date and Time (the MDX queries use the attributes directly). They're only best-practice hints.
- **For the queries of Part 2:** the *Unknown* members sort first (key -1), so `PrevMember` or `ParallelPeriod` on 2022 or on a season of 2022 lands on *Unknown*. Assignments 17 and 18 leave it out explicitly (L-20). Categories sort by name; a query that wants the order of Assignments 9-11 orders by the key.
- **No post dimension and no copied-counters flag in the cube** (W16, L-13): results that need single posts or the retruths with copied counters stay with the SSIS queries (Assignments 9-13).

## Final check

We ran `Assignment14_check.mdx` (C1-C10, on the processed cube) and `Assignment14_check.sql` again on the final database. The ten MDX results match the SQL ones and the results above, cell by cell (C6's 57 category-year cells and C7's 182 season-category cells included): 39,457,587 events, 890,277 posts, 72.21 / 51.82 GB of media, 8,480,226 events in September 2022, 487,297 users in 487,171 accounts.
