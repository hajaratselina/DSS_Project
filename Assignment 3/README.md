# Assignment 3 · Data warehouse schema

The warehouse schema for the Truth Social events, created twice in the group database: tables ending in `_python` (filled by Python in Assignment 5) and tables ending in `_IS` (filled by SSIS in Assignment 7). Both copies have exactly the same columns.

**Database:** server `131.114.50.57` (SQL Server 2022), database `Group_ID_21_DB`, schema **`Group_ID_21`** (group 21). Status on 17 Nov 2026: **22 empty tables created with `Assignment3_DataWarehouse_v4.sql`** (17 Nov, after the team's review).

The choices behind the design are in [`../DECISIONS.md`](../DECISIONS.md) (sections 1 and 2).

## Files

| File | What it does | Changes the database? |
|---|---|---|
| `Assignment3_DataWarehouse_v4.sql` | Drops any older version of the tables (in `dbo` and `Group_ID_21`) and creates the 22 tables with keys and foreign keys | Yes. Run only while the tables are empty |
| `Assignment3_inventory.sql` | Lists every object, the tables with rows and size, and the foreign keys | No |
| `Assignment3_check_schema.sql` | Checks the login, the schema rights and the server's `events` columns | No |
| `Assignment3_server_checks.sql` | Seven checks on the full events table (keys, creation events, top posts, repeats, placeholder times, hours, time order) | No |
| `Assignment3_sample_vs_server.sql` | Compares 2,000 events of our sample with the server, event by event, **without the eight dominant posts** (temporary tables only) | No |
| `Assignment3_timestamp_peaks.sql` | Finds placeholder timestamps from the data: the most repeated timestamps and the last ones | No |

Run them in SSMS with the Unipi VPN on. Earlier versions (v1, a teammate's first script; v2; v3) are replaced by v4 and are not kept. v4: `event_id` NOT NULL and unique; `has_media` may be NULL.

## The schema

```mermaid
erDiagram
  FACT_EVENTS }o--|| DIM_EVENT_TYPE : "type"
  FACT_EVENTS }o--|| DIM_DATE : "date"
  FACT_EVENTS }o--|| DIM_TIME : "hour"
  FACT_EVENTS }o--|| DIM_POST : "on post"
  FACT_EVENTS }o--|| DIM_USER : "actor and author"
  DIM_POST }o--|| DIM_CATEGORY : "category"
  DIM_POST }o--|| DIM_USER : "author"
  DIM_POST ||--o{ BRIDGE_POST_MEDIA : "has"
  BRIDGE_POST_MEDIA }o--|| DIM_MEDIA : "file"
  DIM_POST ||--o{ BRIDGE_POST_HASHTAG : "has"
  BRIDGE_POST_HASHTAG }o--|| DIM_HASHTAG : "tag"
  FACT_EVENTS {
    bigint event_key PK
    int event_type_key FK
    int post_key FK
    int actor_user_key FK
    int author_user_key FK
    int date_key FK
    int time_key FK
    datetime2 event_time
    bit is_repeat
    bit date_usable
    bit time_of_day_usable
    bit dominant_post
  }
  DIM_POST {
    int post_key PK
    bigint post_id UK
    int author_user_key FK
    int category_key FK
    nvarchar post_source
    nvarchar post_kind
    int created_date_key FK
    int created_time_key FK
    bit reposts_trump
  }
  DIM_USER {
    int user_key PK
    bigint user_id UK
    nvarchar username
    bigint same_account_as
  }
  DIM_DATE {
    int date_key PK
    smallint year
    nvarchar season
    smallint season_year
  }
  DIM_TIME {
    int time_key PK
    nvarchar day_night
  }
  DIM_CATEGORY {
    int category_key PK
    int category_id UK
  }
  DIM_EVENT_TYPE {
    int event_type_key PK
    nvarchar event_type_code UK
  }
  DIM_MEDIA {
    int media_key PK
    bigint media_id UK
    nvarchar file_type
  }
  DIM_HASHTAG {
    int hashtag_key PK
    nvarchar hashtag UK
  }
  BRIDGE_POST_MEDIA {
    int post_key PK
    int media_key PK
  }
  BRIDGE_POST_HASHTAG {
    int post_key PK
    int hashtag_key PK
  }
```

The diagram shows keys and the main columns; the full column list is below. In SSMS the same picture is under *Group_ID_21_DB → Database Diagrams* (the 11 `_IS` tables).

![Schema drawn in SSMS](schema.png)

**Grain:** one row of `FACT_EVENTS` = one event (creation, like, retruth or reply) on one post. Every measure (events, likes, posts) is a count of fact rows, filtered by event type.

## Tables

Every table exists twice, as `<name>_python` and `<name>_IS`. Keys ending in `_key` are surrogate keys (INT, BIGINT for events); `-1` is the unknown member (see below).

| Table | Rows (expected) | Columns |
|---|---|---|
| `FACT_EVENTS` | sample 716,643 (`_python`); server 39,457,587 (`_IS`) | `event_key` PK, `event_id` (source id, NOT NULL, unique), `event_type_key`, `post_key`, `actor_user_key` (who acted), `author_user_key` (who wrote the post), `date_key`, `time_key`, `event_time` (UTC), flags `is_repeat`, `date_usable`, `time_of_day_usable`, `time_from_post`, `dominant_post` |
| `DIM_EVENT_TYPE` | 4 | `event_type_key` PK, `event_type_code` (`CR`, `LI`, `RET`, `REP`, unique), `event_type_name`, `description` |
| `DIM_POST` | 929,591 + unknown | `post_key` PK, `post_id` (unique; ARFF posts from 3,000,000), `external_id`, `post_source` (truths / arff), `scrape_year`, `post_kind` (ordinary / reply / retruth / quote), `author_user_key`, `category_key`, `category_source`, `category_confidence`, `model_probability`, `created_at` (UTC), `created_date_key`, `created_time_key`, `original_post_id`, `original_author_user_key`, `reposts_trump`, `quoted_post_id`, `has_media` (NULL = unknown: 2024 and ARFF posts), `like_count`, `retruth_count`, `reply_count`, `has_copied_counters`, `dominant_post` |
| `DIM_USER` | 487,296 + unknown | `user_key` PK, `user_id` (unique), `username`, `follower_count`, `following_count`, `created_month`, `is_profiled`, `counts_unreliable`, `same_account_as`, `is_unknown` |
| `DIM_CATEGORY` | 14 + unknown | `category_key` PK, `category_id` (1–14, unique), `category_code`, `category_name`, `category_kind` (topic / reaction / other / no text), `definition` |
| `DIM_DATE` | one per day + unknown | `date_key` PK (yyyymmdd), `full_date` (unique), `day`, `day_of_week`, `day_name`, `month`, `month_name`, `month_key` (yyyymm), `quarter`, `year`, `season`, `season_year` |
| `DIM_TIME` | 24 + unknown | `time_key` PK (hour 0–23), `hour`, `hour_label`, `day_night` (night 20:00–07:59), `part_of_day` |
| `DIM_MEDIA` | 184,876 | `media_key` PK, `media_id` (unique), `file_extension`, `file_type` (JPG / PNG / GIF), `est_size_kb` (400 / 2048 / 10240), `uploaded_at` |
| `DIM_HASHTAG` | one per hashtag | `hashtag_key` PK, `hashtag` (lower case, without `#`, unique; lower-casing is required because the collation is case-insensitive) |
| `BRIDGE_POST_MEDIA` | 155,188 | `post_key`, `media_key` (together the PK) |
| `BRIDGE_POST_HASHTAG` | one per post and hashtag | `post_key`, `hashtag_key` (together the PK), `found_in` (text / link / both) |

Text columns are `NVARCHAR`; sizes were checked against the cleaned files (longest category definition 227 characters, usernames at most 30). There are 30 foreign keys (15 per copy).

**Unknown members.** Users, posts, categories, dates and hours each have a row with key `-1` ("unknown"), so every foreign key is NOT NULL. Events with `user_id = -1` point to the unknown user; events without a usable time of day point to the unknown hour. These rows are written by the CSVs of Assignment 4, so the Python and SSIS loads fill both copies from the same files.

## Where the columns come from

| Table | Source (folder `cleaned`) |
|---|---|
| `FACT_EVENTS_python` | `events_clean.csv` (Assignment 1): `event_type`, `post_id`, `user_id`, `event_time`, `is_repeat`, `date_usable`, `time_of_day_usable`, `time_from_post`, `dominant_post` |
| `FACT_EVENTS_IS` | the server table `ProjectAdditionalData2627.dbo.events`, with the Assignment 1 rules redone in SSIS (`DECISIONS.md`, L2–L3) |
| `DIM_POST` | `posts_clean.csv` + `posts_arff_clean.csv`, with `post_categories.csv` (Assignment 2) |
| `DIM_USER` | `users_clean.csv` |
| `DIM_CATEGORY` | `categories.csv` (Assignment 2) |
| `DIM_MEDIA`, `BRIDGE_POST_MEDIA` | `media_items.csv`, `post_media.csv` (2022 posts only) |
| `DIM_HASHTAG`, `BRIDGE_POST_HASHTAG` | `text_hashtags.csv` + the 2022 link table `post_hashtags.csv` |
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

- `event_id` runs from 1 to 39,457,587 without gaps; 1,034,697 posts, each with exactly one `CR` event; 304,815 users.
- **`truth_id` is our `post_id`** (the short id of `truths.csv`); merged posts are found through `post_id_map.csv`. There are **no ARFF events** on the server.
- Each post's `LI` events equal its `like_count`: **the events were generated from the posts' counters**, which is why users repeat.
- The top 8 posts are the retruth rows copying Trump's first post: 50,661 events each, **1.03%** of all together (63.5% in the sample, which also holds the ARFF original).
- Placeholder times (`Assignment3_timestamp_peaks.sql`): 27% of creation events sit at exact midnight. Of the 38.4 million other events, 37.4 million have a timestamp of their own; the only piled-up timestamps are exact midnights of 86 days in June–October 2024 (729,405 events, over 500 each): date-only events. The last timestamp, `2024-10-29 00:00` (2,340 events), is the last of these days, not a separate cap. Rule: non-creation events at exact midnight get `time_of_day_usable = 0`, their date stays usable. Creation times are whole minutes.
- The busiest day is 14 July 2024 (76,902 events), the day after the assassination attempt on Donald Trump (13 July 2024).
- Hours: likes are nearly flat (1.02–1.10 million per hour); post creations follow a daily cycle (about 10,000 at 03–05 UTC, about 45,000 at 15–20 UTC); hour 0 is inflated by the midnight placeholders.
- No event lies before its post's creation on the server's clock.
- **The sample's truths events are exact copies of server rows:** 2,000 sampled events (947 `LI`, 361 `RET`, 192 `REP`, 500 `CR`) all found by `event_id`, with the same type, post, user and time. That first draw had 1,256 of its 1,500 non-creation events on the eight dominant posts, so the check was repeated without them (`Assignment3_sample_vs_server.sql`, v2: 984 `LI`, 379 `RET`, 137 `REP`, 500 `CR` on 1,920 posts): **again all 2,000 identical**. So the Assignment 1 event rules work on the server table as they are. The server's creation times differ from the post-id time (−4/−5 h for 2022, 0 h, or many hours), so SSIS takes the creation time from the post.

## How later assignments use the schema

| Assignment | Uses |
|---|---|
| 4 | writes one CSV per table (incl. the −1 rows and the 24 hours) |
| 5 | loads the `_python` tables from those CSVs |
| 6 | downloads ≥ 5% of the server events (≈ 1.97 million) to JSON |
| 7 | loads the `_IS` tables: dimensions from the CSVs, facts from the server |
| 8 | `DIM_TIME.day_night`, `CR` and `LI` events by user |
| 9, 10, 17, 18 | `DIM_POST.category_key`, `DIM_DATE` (month, year, season, `season_year`), `LI` and `CR` events |
| 11 | likes per post, the author, the category, `reposts_trump` |
| 12, 13, 15 | `DIM_USER` (followers, following) and events per account |
| 16 | `DIM_MEDIA.est_size_kb` through `BRIDGE_POST_MEDIA` |
| 14, 19–21 | the cube on the `_IS` tables |
