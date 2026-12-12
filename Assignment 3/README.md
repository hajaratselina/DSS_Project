# Assignment 3: Data warehouse schema

**In short:** a star schema for the events, built twice (`_python` and `_IS`). Schema v6 has 16 tables, 8 per copy: the events fact table and seven dimensions. The user dimension plays two roles (who acts, who wrote the post), there's a junk dimension for the event flags, unknown members (key -1) instead of NULL keys, and the date and hour keys are in US Eastern time.

We create the schema twice in the group database: tables ending in `_python` (filled by Python in Assignment 5) and tables ending in `_IS` (filled by SSIS in Assignment 7). Both copies have exactly the same columns.

**Database:** server `131.114.50.57` (SQL Server 2022), database `Group_ID_21_DB`, schema **`Group_ID_21`** (group 21). As of 3 Dec 2026 it holds the **16 tables of schema v6** (`Assignment3_DataWarehouse_v6.sql`), 8 per copy, loaded by Assignment 5 (reloaded 1 Dec) and Assignment 7 (reloaded 2 Dec), with every check passed.

**Schema v5 (25 Nov, after the project check).** The instructors told us to keep the schema as simple as the queries allow and to say so in the report. Only Assignment 16 asks about media and no query asks about hashtags, so v5 drops the four tables v4 had for them (`DIM_MEDIA`, `DIM_HASHTAG`, `BRIDGE_POST_MEDIA`, `BRIDGE_POST_HASHTAG`) and keeps the information as **indicators**: on the post (`media_count`, `media_kb`, `media_kb_first_use`, `hashtag_count`) and on the fact table (the post's `category_key`, `post_created`, and the media numbers on each post's creation row). That way every query in Assignments 8-21 is a sum or a count on one fact table, and the cube doesn't need a post dimension (`DECISIONS.md` W16). The full v4 schema could answer more questions (e.g. which hashtags trend), but v5 answers exactly the ones asked, more simply.

**Schema v6 (28 Nov, after the team's review; loaded 29 Nov - 1 Dec).** Same star, with these changes (all logged in [`../DECISION_LOG.md`](../DECISION_LOG.md)):
- **US Eastern clock** for every date and hour key (`event_time` and `created_at` stay in UTC for tracing; L-07).
- **Placeholder dates** (a like, retruth or reply at exact midnight on the server, or at the end-of-day value or the cap in the sample) point to the **unknown date and hour (-1)**, with `date_usable = 0` (L-01).
- **`DIM_FLAGS`**, a junk dimension with the 16 combinations of `is_repeat`, `dominant_post`, `post_created` and `media_known`. The fact gets `flags_key` (L-09).
- **`media_known`** on the fact: 1 when the post has media data, so we can tell "unknown" from "none" while the media measures stay 0 (L-02).
- **`quarter_key`** (YYYYQ) and **`season_key`** in `DIM_DATE` for the cube's levels (L-08); **`part_of_day` nested** inside `day_night` (L-03).
- **`same_account_as`** also for user ids with the same username: 204 ids under 78 usernames, 126 of them linked to the lowest id (L-10).

The reasons behind the design are in [`../DECISIONS.md`](../DECISIONS.md) (sections 1 and 2).

## Files

| File | What it does | Changes the database? |
|---|---|---|
| `Assignment3_DataWarehouse_v6.sql` | **The current one.** Drops every older version of the tables (v1-v6, in `dbo` and `Group_ID_21`) and creates the 16 tables, empty, with keys, foreign keys and check constraints; ends with a check query (26 foreign keys, 4 checks). **Guard (1 Dec):** it stops before dropping anything if any table has rows | Yes: recreates the tables empty, so they need reloading with Assignments 5 and 7. To rebuild on purpose, empty the tables first |
| `Assignment3_inventory.sql` | Lists every object, the tables with their rows and size, and the foreign keys | No |
| `Assignment3_check_schema.sql` | Checks the login, the schema rights and the server's `events` columns; section 5 lists the v6 tables with their column, foreign-key and check counts | No |
| `Assignment3_server_checks.sql` | Seven checks on the full events table (keys, creation events, top posts, repeats, placeholder times, hours, time order) | No |
| `Assignment3_sample_vs_server.sql` | Compares 2,000 events from our sample with the server, one by one, **leaving out the eight dominant posts** (temporary tables only) | No |
| `Assignment3_timestamp_peaks.sql` | Finds placeholder timestamps from the data: the most repeated timestamps and the last ones | No |

Run them in SSMS with the Unipi VPN on. We only keep the current script here. Earlier versions are in the Git history (we removed v4 and v5 on 2 Dec because, without the guard, they'd drop the loaded tables). The history: v1 (a teammate's first script), v2, v3; v4 (17 Nov): `event_id` NOT NULL and unique, `has_media` may be NULL, hashtag column widened to 500 on 22 Nov; v5 (25 Nov): no bridges, indicators instead; v6 (28 Nov): see above.

## The schema

```mermaid
erDiagram
  FACT_EVENTS }o--|| DIM_EVENT_TYPE : "type"
  FACT_EVENTS }o--|| DIM_DATE : "date"
  FACT_EVENTS }o--|| DIM_TIME : "hour"
  FACT_EVENTS }o--|| DIM_POST : "on post"
  FACT_EVENTS }o--|| DIM_USER : "actor and author"
  FACT_EVENTS }o--|| DIM_CATEGORY : "category"
  FACT_EVENTS }o--|| DIM_FLAGS : "flags"
  DIM_POST }o--|| DIM_CATEGORY : "category"
  DIM_POST }o--|| DIM_USER : "author"
  FACT_EVENTS {
    bigint event_key PK
    bigint event_id UK
    int event_type_key FK
    int post_key FK
    int actor_user_key FK
    int author_user_key FK
    int category_key FK
    int date_key FK
    int time_key FK
    tinyint flags_key FK
    datetime2 event_time
    bit is_repeat
    bit post_created
    bit media_known
    int media_kb
    int media_kb_first_use
    bit time_of_day_usable
    bit dominant_post
  }
  DIM_POST {
    int post_key PK
    bigint post_id UK
    int author_user_key FK
    int category_key FK
    nvarchar post_kind
    bit reposts_trump
    int media_count
    int media_kb
    int media_kb_first_use
    int hashtag_count
  }
  DIM_USER {
    int user_key PK
    bigint user_id UK
    nvarchar username
    bigint follower_count
    bigint same_account_as
  }
  DIM_DATE {
    int date_key PK
    smallint year
    nvarchar season
    smallint season_year
    int quarter_key
    int season_key
  }
  DIM_TIME {
    int time_key PK
    nvarchar day_night
    nvarchar part_of_day
  }
  DIM_FLAGS {
    tinyint flags_key PK
    bit is_repeat
    bit dominant_post
    bit post_created
    bit media_known
  }
  DIM_CATEGORY {
    int category_key PK
    int category_id UK
  }
  DIM_EVENT_TYPE {
    int event_type_key PK
    nvarchar event_type_code UK
  }
```

The diagram shows the keys and the main columns. The full column list is below. In SSMS the same picture is under *Group_ID_21_DB -> Database Diagrams* (the 8 `_IS` tables).

![Schema drawn in SSMS](schema.png)

*(The SSMS picture `schema.png` shows the 8 `_IS` tables of v6 with their 13 foreign keys, redrawn on 1 Dec.)*

**Grain:** one row of `FACT_EVENTS` = one event (creation, like, retruth or reply) on one post. Every measure is a count or a sum of fact rows: events and likes count rows (by event type), posts are `SUM(post_created)`, and media storage is `SUM(media_kb)` or `SUM(media_kb_first_use)`.

## Tables

Every table exists twice, as `<name>_python` and `<name>_IS`. Keys ending in `_key` are surrogate keys (INT, BIGINT for events); `-1` is the unknown member (see below).

| Table | Rows (expected) | Columns |
|---|---|---|
| `FACT_EVENTS` | sample 716,643 (`_python`); server 39,457,587 (`_IS`) | `event_key` PK (= `event_id` in both copies), `event_id` (source id, NOT NULL, unique), `event_type_key`, `post_key`, `actor_user_key` (who acted), `author_user_key` (who wrote the post), `category_key` (the post's category), `date_key`, `time_key` (US Eastern; -1 for a placeholder date), `flags_key` (v6), `event_time` (UTC), flags `is_repeat`, `date_usable`, `time_of_day_usable`, `time_from_post`, `dominant_post`, the v5 indicators `post_created` (1 on the post's counted creation), `media_count`, `media_kb`, `media_kb_first_use` (on that row, else 0), and `media_known` (v6: the post has media data). Check: `flags_key` = `is_repeat` + 2*`dominant_post` + 4*`post_created` + 8*`media_known` |
| `DIM_EVENT_TYPE` | 4 | `event_type_key` PK, `event_type_code` (`CR`, `LI`, `RET`, `REP`, unique), `event_type_name`, `description` |
| `DIM_POST` | 929,591 + unknown | `post_key` PK, `post_id` (unique; ARFF posts from 3,000,000), `external_id`, `post_source` (truths / arff), `scrape_year`, `post_kind` (ordinary / reply / retruth; a quote is marked by `quoted_post_id`), `author_user_key`, `category_key`, `category_source`, `category_confidence`, `model_probability`, `created_at` (UTC), `created_date_key`, `created_time_key` (US Eastern), `original_post_id`, `original_author_user_key`, `reposts_trump`, `quoted_post_id`, `like_count`, `retruth_count`, `reply_count`, `media_count`, `media_kb`, `media_kb_first_use` (NULL = unknown: 2024 and ARFF posts), `hashtag_count`, `has_copied_counters`, `dominant_post` |
| `DIM_USER` | 487,296 + unknown | `user_key` PK, `user_id` (unique), `username`, `follower_count`, `following_count`, `created_month`, `is_profiled`, `counts_unreliable`, `same_account_as` (the lowest id with the same username; set on 126 ids), `is_unknown` |
| `DIM_CATEGORY` | 14 + unknown | `category_key` PK, `category_id` (1-14, unique), `category_code`, `category_name`, `category_kind` (topic / reaction / other / no text), `definition` |
| `DIM_DATE` | 1,690 days (7 Feb 2022 - 23 Sep 2026, US Eastern) + unknown | `date_key` PK (yyyymmdd), `full_date` (unique), `day`, `day_of_week`, `day_name`, `month`, `month_name`, `month_key` (yyyymm), `quarter`, `quarter_key` (yyyyq), `year`, `season`, `season_year`, `season_key` (season year × 10 + --4) |
| `DIM_TIME` | 24 + unknown | `time_key` PK (hour 0-23), `hour`, `hour_label`, `day_night` (night 20:00-07:59), `part_of_day` (Morning 08-11, Afternoon 12-15, Evening 16-19, Night 20-07, nested in `day_night`) |
| `DIM_FLAGS` (v6) | 16 | `flags_key` PK (0-15), `is_repeat`, `dominant_post`, `post_created`, `media_known`, and a readable label for each ("Repeat" / "First time" ...). Check: the key is the flag formula |

Text columns are `NVARCHAR`, with sizes checked against the cleaned files (longest category definition 227 characters, usernames at most 30). There are 26 foreign keys (13 per copy) and 4 check constraints (2 per copy: the `flags_key` formula on `DIM_FLAGS` and on `FACT_EVENTS`).

**Unknown members.** Users, posts, categories, dates and hours each have a row with key `-1` ("unknown"), so every foreign key can be NOT NULL. Events with `user_id = -1` point to the unknown user. Events with a placeholder date point to the unknown date and hour (v6, L-01). The Assignment 4 CSVs write these rows, so the Python and SSIS loads fill both copies from the same files.

## Where the columns come from

| Table | Source (folder `cleaned`) |
|---|---|
| `FACT_EVENTS_python` | `events_clean.csv` (Assignment 1): `event_type`, `post_id`, `user_id`, `event_time`, `is_repeat`, `date_usable`, `time_of_day_usable`, `time_from_post`, `dominant_post` |
| `FACT_EVENTS_IS` | the server table `ProjectAdditionalData2627.dbo.events`, with the Assignment 1 rules redone in SSIS (`DECISIONS.md`, L2-L3) |
| `DIM_POST` | `posts_clean.csv` + `posts_arff_clean.csv`, with `post_categories.csv` (Assignment 2); the indicators from `media_items.csv`, `post_media.csv` (2022 posts only), `text_hashtags.csv` and the 2022 link table `post_hashtags.csv` |
| `DIM_USER` | `users_clean.csv` |
| `DIM_CATEGORY` | `categories.csv` (Assignment 2) |
| `DIM_DATE`, `DIM_TIME` | generated by the Assignment 4 script |

## What we found on the server (17 Nov 2026)

The full events table `ProjectAdditionalData2627.dbo.events` (columns `event_id` int, `event_type` text, `truth_id` int, `user_id` int, `timestamp` datetime) is **read-only** for us.

| Type | Events | Unknown user | Repeats (same type, post, user) |
|---|---|---|---|
| `LI` like | 25,345,226 | 3,800,636 | 61.4% |
| `RET` retruth | 9,763,673 | 1,466,899 | 53.2% |
| `REP` reply | 3,313,991 | 497,307 | 36.5% |
| `CR` creation | 1,034,697 | 0 | 0 |
| **Total** | **39,457,587** | 5,764,842 | |

- `event_id` runs from 1 to 39,457,587 with no gaps; 1,034,697 posts, each with exactly one `CR` event; 304,815 users.
- **`truth_id` is our `post_id`** (the short id from `truths.csv`). Merged posts are found through `post_id_map.csv`. There are **no ARFF events** on the server.
- About 95% of posts have exactly as many `LI`, `RET` and `REP` events as their `like_count`, `retruth_count` and `reply_count` (94.6%, 96.3%, 94.6%; `Assignment7_assumption_checks.sql` C2). So **the events were generated from the posts' counters**, which is why users repeat.
- The top 8 posts are the retruth rows copying Trump's first post: 50,661 events each, **1.03%** of all events together (63.5% in the sample, which also has the ARFF original).
- Placeholder times (`Assignment3_timestamp_peaks.sql`): 27% of creation events are at exact midnight. Of the 38.4 million other events, 37.4 million have a timestamp of their own. The only piled-up timestamps are exact midnights on 86 days in June-October 2024 (729,405 events, over 500 each), so those are date-only events. The last timestamp, `2024-10-29 00:00` (2,340 events), is just the last of these days, not a separate cap. Our rule: non-creation events at exact midnight get the unknown date and hour (v6; under v5 their date was still used). 729,843 of the 729,844 fall on their post's creation day, so the date is the post's, not the event's (L-01). Creation times are whole minutes.
- **Busiest days (corrected 28 Nov; v6 warehouse figures, US Eastern, known dates only):** the 15 busiest days are all 1-15 September 2022 (top: 14 Sep, 394,680 events). Our earlier claim, 14 July 2024 with 76,902 events, was counting placeholder dates (60% of that day's events). In 2024 the busiest days are 15-19 July (18 Jul 78,224), the week after the assassination attempt on Donald Trump (13 July), which is also the week of the Republican National Convention (L-04).
- Hours: likes are almost flat (1.02-1.10 million per hour), while post creations follow a daily cycle (about 10,000 at 03-05 UTC, about 45,000 at 15-20 UTC, i.e. about 11:00-16:00 in New York). Hour 0 was inflated by the midnight placeholders, which v6 moves to the unknown hour.
- No event comes before its post's creation on the server's clock.
- **The sample's truths events are exact copies of server rows:** 2,000 sampled events (947 `LI`, 361 `RET`, 192 `REP`, 500 `CR`) were all found by `event_id`, with the same type, post, user and time. That first draw had 1,256 of its 1,500 non-creation events on the eight dominant posts, so we redid the check without them (`Assignment3_sample_vs_server.sql`, v2: 984 `LI`, 379 `RET`, 137 `REP`, 500 `CR` on 1,920 posts), and **again all 2,000 were identical**. So the Assignment 1 event rules work on the server table as they are. The server's creation times differ from the post-id time (-4/-5 h for 2022, 0 h, or many hours), so SSIS takes the creation time from the post.

## How the later assignments use the schema

| Assignment | Uses |
|---|---|
| 4 | writes one CSV per table (including the -1 rows and the 24 hours) |
| 5 | loads the `_python` tables from those CSVs |
| 6 | downloads ≥ 5% of the server events (≈ 1.97 million) to JSON |
| 7 | loads the `_IS` tables: dimensions from the CSVs, facts from the server |
| 8 | `DIM_TIME.day_night` (US Eastern), `post_created` and `LI` events by user |
| 9, 10, 17, 18 | `FACT_EVENTS.category_key`, `DIM_DATE` (month, year, season, `season_year`), `LI` events and `post_created` |
| 11 | likes per post, the author, the category, `reposts_trump` |
| 9-11 | `DIM_POST.has_copied_counters`, for the second result without the retruths with copied counters (L-13) |
| 12, 13, 15 | `DIM_USER` (followers, following) and events per account (`same_account_as` if set, otherwise the user's id) |
| 16 | `SUM(media_kb)` (every use) or `SUM(media_kb_first_use)` (each file once) by year; averages over the years with `media_known = 1` |
| 14, 19-21 | the cube on the `_IS` tables: one fact table, dimensions date (with quarter and season keys), hour, event type, category, flags, user (actor, author) |

## Final check

We ran four of the five check scripts again on the final database, and the results are the ones above. (We didn't rerun `Assignment3_sample_vs_server.sql`: neither the sample nor the server's events have changed since.)

- `check_schema` and `inventory`: user `Group_ID_21`, the 16 v6 tables (8 per copy) with their row counts, 26 foreign keys, and the check constraints on `DIM_FLAGS` and `FACT_EVENTS`;
- `server_checks`: 39,457,587 events with unique ids 1-39,457,587, 1,034,697 posts with one creation each, 304,815 users, the repeats and unknown users in the table above, and no event before its post's creation;
- `timestamp_peaks`: the 86 piled-up midnights of 2024 (729,405 events) and the last timestamp `2024-10-29 00:00` (2,340 events).
