# Decisions and assumptions

The choices we made where the data or the project text leaves room for interpretation. Each one has its reason, so the report's Assumptions paragraph can be written from this file. **All are adopted as of 17 Nov 2026** (revised the same evening after the team's review; on 18 Nov, L3 revised and L5–L8, W14–W15 added from the lab lessons 1–13). Where a choice changes data, the data is flagged rather than deleted, so a different answer at the 27 Nov project check means changing a filter, not rebuilding.

Numbers refer to the cleaned files (Assignments 1 and 2) and to the server's full events table `ProjectAdditionalData2627.dbo.events`, checked on 17 Nov (see `Assignment 3/README.md`).

## 1. Reading the data

| # | Decision | Reason |
|---|---|---|
| D1 | **Event times are used as given, with three exceptions.** Creation events (`CR`) take the time of their post (from the post id, UTC). Events with a placeholder date (`date_usable = 0`: 1,742 in the sample) stay in every count but are left out of time-based queries. Events of other types at exact midnight or at a placeholder timestamp get `time_of_day_usable = 0` and are left out of hour-based queries. The placeholder timestamps were taken **from the data** (`Assignment3_timestamp_peaks.sql`, 17 Nov): on the server, 37.4 of the 38.4 million non-creation events have a timestamp of their own, and the only piled-up timestamps are **exact midnights of 86 days in June–October 2024** (729,405 events, over 500 each): events recorded with a date only. Their **date stays usable**, their time of day does not. `2024-10-29 00:00` (2,340 events, the last timestamp) is the last of these date-only days, not a separate cap. The sample's cap `2026-09-20 13:59:59.999` occurs only in ARFF events. | The data never says how events were produced. On the server, 27% of creation events sit at exact midnight, and creation times differ from the post id time by −4/−5 h (US Eastern, 2022), 0 h, or many hours (date-only). Flagging keeps everything and marks what is doubtful. |
| D2 | **UTC everywhere**, including the hour dimension. | One clock for posts and events. The post ids give UTC; the 2022 source creation times were US Eastern. |
| D3 | **Likes are the `LI` events.** `like_count` stays a post attribute, for comparison only. | Matches the event grain and can be sliced by time and user. On the server each post's `LI` events equal its `like_count`, so the two agree for the truths posts. |
| D4a | **The dominant posts are kept and flagged (`dominant_post`).** Main results use all events. Assignments 10 and 11 are also reported without them. **About 3,000 other retruths also carry copied counters** (around 19,500 events in the sample, found by a teammate): they are flagged with `has_copied_counters` on the post and mentioned in the report; only the nine big ones get `dominant_post`. | Eight retruth rows copy the counters and events of Trump's first post ("I'M BACK! #COVFEFE"). On the server they hold 405,288 events, **1.03%** of all; in the provided sample, which also contains the ARFF original, the nine posts hold 63.5%. All eight are Reactions with 31,340 likes each and reposts of Trump, so they matter for 10 and 11 only. |
| D4b | **Repeated events are counted as given and only flagged (`is_repeat`).** No "without repeats" results. Queries that need different users use a distinct count of users. | The events were generated from the posts' counters with users drawn at random: on the server 61% of likes, 53% of retruths and 37% of replies repeat a (type, post, user). Dropping them would remove most of the likes and break the match with `like_count`. |
| D5 | **Only the course files are used**, not the original Zenodo tables. | The project is graded on the given dataset; mixing sources risks mismatched ids. 153,338 retruths therefore keep an unresolved original. |
| D6 | **The provided events sample and the server table cover different posts.** The sample's truths events are exact copies of server rows (2,000 of 2,000 checked); its ARFF events (232,647) are not on the server. So `FACT_EVENTS_python` has ARFF events and `FACT_EVENTS_IS` has none. Hand checks of `_IS` results against `_python` use truths posts only. | The server's `truth_id` is a 32-bit int (max 2,383,524) and its `event_id` runs 1 … 39,457,587 without gaps; the sample's ARFF events have ids up to 131 million. The server table is read-only for every group. |

## 2. Warehouse design (Assignment 3)

| # | Decision | Reason |
|---|---|---|
| W1 | **Grain: one fact row per event.** | The finest level; every count rolls up from it. |
| W2 | **One fact table with an event type dimension** (`CR`, `LI`, `RET`, `REP`). | "How many of each" without unions. |
| W3 | **One post dimension with `post_source`** (`truths` / `arff`). | Same kind of object; the source keeps the counters of the two sources apart (2022 counters are compressed, ARFF ones are not). |
| W4 | **One user dimension, used twice** in the fact table: acting user and author. | Standard role-playing dimension. |
| W5 | **Twin authors: both ids kept, `same_account_as` points the second id to the first** (`cpac` 97/38288, `AP` 1173/24290, `Glogirl35` 6364/44151, `brettsforeal` 7838/40049). | Same username and profile URL, so almost certainly one account, but merging would rewrite keys. Only `cpac` has posts under both ids. |
| W6 | **Own category dimension (14 rows), linked through the post;** `category_source`, `category_confidence` and `model_probability` stay on the post. | Easy to slice in the cube; the label quality can be filtered in the report. |
| W7 | **Hashtags: the text tables for every post plus the 2022 link table for what the text misses,** one row per post and hashtag, in a bridge table with `found_in` (text / link / both). **Hashtags are lower-cased (and `#` removed) before loading**: the database collation is case-insensitive, so `MAGA` and `maga` would break the unique rule. | One method for all years without losing the 2,022 posts only the link table has. |
| W8 | **Media: a media dimension (one row per distinct file) and a post–media bridge.** File types JPG (jpg and jpeg), PNG, GIF; size estimates 400 KB, 2 MB, 10 MB. **`has_media` is 1/0 for 2022 posts and NULL (unknown) for 2024 and ARFF posts**, which have no media data. | A post can have several files and a file can be used by several posts. Media exist for 2022 posts only. |
| W9 | **No URL table.** URLs stay in the cleaned files. | No assignment needs them. |
| W10 | **Date dimension (day → month → quarter → year, plus season) and an hour dimension (24 rows).** **Seasons are meteorological:** winter Dec–Feb, spring Mar–May, summer Jun–Aug, autumn Sep–Nov, with a `season_year` that counts December with the following winter. The hour dimension has a day/night band: **night 20:00–07:59, day 08:00–19:59**. | Small dimensions that cover Assignments 8 and 18. Whole-month seasons are simple to compute and explain; `season_year` makes "the same season of the previous year" well defined. |
| W13 | **`event_id` is NOT NULL and unique in the fact table** (besides the surrogate `event_key`). | The server's and the sample's ids are unique and share one id space; the rule catches double loads. |
| W14 | **Surrogate keys are generated in Python (Assignment 4), not with `IDENTITY`.** SSIS loads the dimension CSVs with their keys as they are, and gets the fact keys with Lookups on the natural keys (`post_id`, `user_id`, the date, the hour, the event code), all unique in the dimensions. | Both copies (`_python`, `_IS`) then share the same keys, so `_IS` results can be checked by hand against `_python`. The lab's `IDENTITY` + Lookup pattern (lesson 12) is described in the report as the alternative. |
| W15 | **No slowly changing dimensions.** The data are one snapshot (counts and profiles as scraped). If profiles changed over time, follower counts and username would be type 1 (overwrite), and a changing account category would be type 2. | Lab lessons 12–15; worth one line in the report and the oral. |
| W11 | **Unknown members have key −1** (user, post, category, date, hour); every foreign key is NOT NULL. The −1 rows are written by the Assignment 4 CSVs, not by the table script. | SSAS handles NULL foreign keys badly; one source of rows for the Python and SSIS loads. |
| W12 | **All tables live in schema `Group_ID_21`** of `Group_ID_21_DB`. | One prefix for SSIS, SSAS and every query. |

## 3. Loading (Assignments 4–7)

| # | Decision | Reason |
|---|---|---|
| L1 | Assignments 5 and 7 load "the CSVs prepared in Assignment 5": read as **the CSVs of Assignment 4** (a typo in the project text). | Assignment 4 is the one that writes them. |
| L2 | SSIS maps the server's `truth_id` to our `post_id` through `post_id_map.csv` (merged posts); unknown ids → post −1. | The server keeps ids that cleaning merged into another post. |
| L3 | SSIS converts the server's `event_type` (a `text` column) with a **Data Conversion** and **redoes the Assignment 1 event rules with native components**: creation time from the post (Lookup on `DIM_POST`), `date_usable` and `time_of_day_usable` (Derived Column: exact midnight → 0), `dominant_post` (from the post). **One exception to "minimise SQL in the nodes":** `is_repeat` comes from `ROW_NUMBER() OVER (PARTITION BY event_type, truth_id, user_id ORDER BY event_id)` in the OLE DB source query (first = lowest `event_id` = 0, the others 1; unknown users never repeats). | The project text asks for the Assignment 1 preprocessing in SSIS with native components where possible. For `is_repeat` the native path needs a Sort or an Aggregate over 39.5 million rows, both **blocking** (they hold every row in memory before passing any on, lab lesson 11); one window function on the server is far cheaper. The report names this as the single SQL exception and why. |
| L5 | **CSV conventions of Assignment 4** (lab lessons 3–5): UTF-8 without BOM, comma delimiter, `csv.writer` quoting (a value with a comma, quote or line break is enclosed in `"`), one header row, files opened with `newline=''`; empty field = NULL; dates `YYYY-MM-DD`, times `YYYY-MM-DD HH:MM:SS.fff`; flags 0/1. One CSV per table, the −1 rows first. Checks after writing: rows in = rows out (+1 unknown row), every foreign key found in its dimension file, read-back with `csv.reader`. Scripts run on Python 3.9–3.11 (the course asks for Anaconda with Python below 3.12). | The `toCSV` demo of lesson 9 broke on last names with a comma because the file had no text qualifier; our category definitions contain commas. |
| L6 | **SSIS flat-file sources** (Assignment 7): text qualifier `"`, code page 65001 (UTF-8), header row; dimensions loaded before facts; OLE DB destination in fast load with a moderate commit size (for example 10,000), so a redirected error rejects only its batch. Every Lookup's no-match output goes to the unknown member (−1) and its rows are counted. | The lesson 9 demo showed that with fast load a single bad row sends its whole batch to the error output. |
| L7 | **Python upload (Assignment 5)** with pyodbc: a prepared `INSERT … VALUES (?, …)`, `executemany` with `fast_executemany = True`, batches of 5,000–10,000 rows, a commit per batch, dimensions before facts, a row-count check per table at the end. Credentials come from environment variables (or a file listed in `.gitignore`), never from the repository. Driver: ODBC Driver 17 or 18 for SQL Server (18 may need `TrustServerCertificate=yes`). | "Efficient and scalable" in the project text; the patterns of lessons 6–8. |
| L8 | **Download of Assignment 6:** the events with `event_id % 20 = 0`, which is exactly 1,972,879 events (5.0%), because the server's `event_id` runs 1 … 39,457,587 without gaps. Read with `fetchmany` in chunks and written as **one valid JSON array** (opened with `[`, objects separated by commas, closed with `]`), so memory stays small. The script then compares the share of each event type in the file with the full table. | Repeatable and exact; only the 5% travels over the VPN. Stratified selection sampling (lesson 6) would also be exact per event type, but it reads all 39.5 million rows; `TABLESAMPLE` returns whole pages, not single rows; `ORDER BY NEWID()` sorts the whole table. |
| L4 | During the SSIS load of `FACT_EVENTS_IS` (39.5 million rows) the fact table's foreign keys may be disabled and re-enabled with a check afterwards. | Row-by-row key checks slow a load this size. |

## 4. Reading the queries (Assignments 8–21)

| # | Assignment | How we read it |
|---|---|---|
| Q8 | Night-day score per user | Posts: the user's `CR` events at night / at day (author's own posts, incl. retruths). Likes: the `LI` events the user made, at night / at day. Only `time_of_day_usable = 1`. Users with no day events get no score (listed, not divided by zero). The report notes that likes are nearly flat over the hours, while posts follow a real daily cycle. |
| Q9 | Cumulative likes per category and month / total posts | Per category and month m: likes (`LI` events) on the category's posts from the first month up to m, divided by the posts of the category (`CR` events, incl. retruths) up to m. The per-month figure is shown beside it. Months by event date, `date_usable = 1`. |
| Q10 | Category average against the others | Average likes per post of the category / average likes per post of all other categories together. Every post counts, also those with 0 likes. Also reported without the dominant posts (D4a). |
| Q11 | Trending and flopping per user and category | Per author: mean and (population) standard deviation of likes per post over **all** the author's posts. A post is trending if likes ≥ mean + 1 sd, flopping if likes ≤ mean − 1 sd. Per author and category: trending percentage = trending / posts; trending factor = (trending − flopping) / (trending + flopping), 0 when both are 0. Edge cases: an author with one post, or with sd 0, has no trending or flopping posts (percentage 0, factor 0) and is listed. The same statistics in a second file for posts that repost Donald Trump (`reposts_trump = 1`), also without the dominant posts. |
| Q15 | Events per account and month | Account = the acting user; plus the total over all accounts. |
| Q16 | Media storage per year | Year = year of the post. **The query counts a file every time it is used** (each post–media link); the report explains the switch to "each distinct file once" (a distinct count of `media_key`). Media exist for 2022 only. |
| Q17 | % change of events per category vs the previous year | (events in year y − events in y−1) / events in y−1; empty for the first year. Calendar years by event date, `date_usable = 1`. |
| Q18 | Seasons above the previous year's average | For season s of `season_year` y: categories whose likes exceed the average likes per category in season s of y−1; % increase = (likes − that average) / that average. |
| Q20–21 | Dashboards | Times in UTC; a note on the dominant posts where they show. |

## 5. Small items, settled

- The ARFF posts get `scrape_year = 2026` (our assumption: the archive copy was taken in 2026); their counters are never mixed with the truths counters.
- The 5 case-only username pairs (and `cpac`) stay separate users, flagged.
- 6,133 retruths that name themselves as their original keep no original (`original_post_id` NULL).
- 70 pairs of ordinary posts sharing an `external_id` stay separate posts (joins always use `post_id`).
- 202 posts that hold page code instead of a text stay in "Other".
- Language is not derived; the place list is small and hand-made.
- COVID and health stays a category at 1.8% (rule: a class under 2% is merged only if the classifier cannot tell it apart, Test-2 F1 < 0.5; COVID 0.64).

## Notes for the report (from the team's review, 17 Nov)

- **Hand check of the categories:** the human check of 50 posts by two teammates is the **main validation**; Claude's reading of 200 posts is a preliminary, AI-assisted reading and is reported second. The 71.5% figure is **weighted per distinct text** (each stratum weighted by its number of distinct texts); weighted per post it is about 74%. The report says which weighting each figure uses.
- **Cluster hints are not stable between runs:** about 2,000 posts change label from one clustering run to the next (Assignment 2, Part 3). One line in the report.
- **Copied counters:** besides the nine dominant posts, about 3,000 retruths carry their original's counters (around 19,500 sample events); see D4a.
- **The comparison of sample and server** was redone without the eight dominant posts (v1 had 1,256 of its 1,500 non-creation events on them): v2, 2,000 events on 1,920 posts, all identical to the server rows.
- **For Assignment 20:** the busiest day on the server is **14 July 2024** (76,902 events, twice any other day), the day after the assassination attempt on Donald Trump in Butler, Pennsylvania (13 July 2024): a candidate for the dashboard on the reaction to a specific event.

## Still open (not decisions)

- **Human check of 50 post labels** (Assignment 2): two teammates, blind; the report quotes their fit rate.
- **Ask at the 27 Nov check:** why the events sample includes ARFF events that the full events table lacks, and whether the assumptions above are acceptable.
