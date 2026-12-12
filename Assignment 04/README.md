# Assignment 4: One CSV per warehouse table

**In short:** we write one CSV per warehouse table, using only the standard library. The run on 30 Nov (schema v6) writes 8 CSVs and every check passes: keys, read-back, uniqueness, the flag formula, and the Eastern creation keys.

`Assignment4_split_csv.ipynb` (the notebook, with explanations and the results of the run) and `Assignment4_split_csv.py` (the same code as a command-line script) turn the cleaned data from Assignments 1 and 2 into one CSV per table of the Assignment 3 schema (**schema v6**, `Assignment3_DataWarehouse_v6.sql`: 8 tables, no bridges). The same CSVs fill both copies of the warehouse: the `_python` tables (Assignment 5, Python) and the dimensions of the `_IS` tables (Assignment 7, SSIS).

**Standard library only** (no pandas or similar, as the project requires). Run on Python 3.12.7; it also compiles on 3.11 (`DECISIONS.md` L5).

## How to run

The script expects the usual project layout:

```
Project/
├── cleaned/            input: the files written by Assignments 1 and 2
├── dw_csv/             output: created by the script
└── Assignment 04/
    ├── Assignment4_split_csv.ipynb
    └── Assignment4_split_csv.py
```

In Jupyter, open the notebook and run all cells (*Restart & Run All*). Or, from the `Assignment 04` folder:

```
python Assignment4_split_csv.py
```

A full run takes about 3 minutes and about 1.5 GB of memory. It prints the rows written per table, a few counts (for example how many retruths repost Trump) and the result of its checks, and ends with `all checks passed`.

**Input files** (folder `cleaned`): `posts_clean.csv`, `posts_arff_clean.csv`, `post_id_map.csv`, `users_clean.csv`, `events_clean.csv`, `categories.csv`, `post_categories.csv`, `media_items.csv`, `post_media.csv`, `text_hashtags.csv`, `post_hashtags.csv`, `hashtag_items.csv`, `quotes_clean.csv`.

`dw_csv` isn't in the repository (too big), but anyone can rebuild it with the script.

## Output

| File | Table | Rows (run of 30 Nov) | Notes |
|---|---|---|---|
| `dim_date.csv` | `DIM_DATE` | 1,690 (2022-02-07 to 2026-09-23, US Eastern) + unknown | meteorological season; `season_year` counts December with the next winter; `quarter_key` (yyyyq) and `season_key` (L-08) |
| `dim_time.csv` | `DIM_TIME` | 24 + unknown | US Eastern hours; night = 20:00-07:59; Morning 08-11, Afternoon 12-15, Evening 16-19 nested in the day (L-03) |
| `dim_event_type.csv` | `DIM_EVENT_TYPE` | 4 | `CR`, `LI`, `RET`, `REP` (the server's codes) |
| `dim_category.csv` | `DIM_CATEGORY` | 14 + unknown | key = the Assignment 2 category id 1-14 |
| `dim_flags.csv` | `DIM_FLAGS` | 16 | every combination of `is_repeat`, `dominant_post`, `post_created`, `media_known`, with labels (L-09) |
| `dim_user.csv` | `DIM_USER` | 487,296 + unknown | `same_account_as` points to the lowest id with the same username: 204 ids under 78 usernames, 126 of them linked, including the 4 twin accounts (L-10) |
| `dim_post.csv` | `DIM_POST` | 929,591 + unknown | truths and ARFF posts; category, creation time (UTC) with its US Eastern date and hour keys, retruth original, `reposts_trump`, counters, flags, and the indicators `media_count`, `media_kb`, `media_kb_first_use`, `hashtag_count` |
| `fact_events.csv` | `FACT_EVENTS_python` | 716,643 | the events sample, with the post's category, `post_created`, the media indicators, `media_known` and `flags_key`; `FACT_EVENTS_IS` is loaded from the server by SSIS instead |

**Schema v5 (25 Nov, after the project check):** the media and hashtag dimensions and their two bridge tables are gone. Only Assignment 16 asks about media and no query asks about hashtags, so we keep both as numbers per post (`DECISIONS.md` W16). **Schema v6 (28 Nov):** US Eastern keys, placeholder dates to -1, `dim_flags`, `media_known`, quarter and season keys, nested day parts and linked usernames ([`../DECISION_LOG.md`](../DECISION_LOG.md) L-01 to L-10).

## Rules the script follows

All of them are in [`../DECISIONS.md`](../DECISIONS.md).

- **Keys** (W11, W14). We generate the surrogate keys here: 1, 2, 3 ... in the order of the input files (category keys are the category ids). Every dimension that can be missing has an **unknown member with key -1**, written as its first row, so every foreign key has a value.
- **File format** (L5). UTF-8 without BOM, comma delimiter, values with a comma, quote or line break in `"`, one header row, empty field = NULL, dates `YYYY-MM-DD`, times `YYYY-MM-DD HH:MM:SS.fff` (UTC), flags 0/1.
- **Posts.** `post_kind` is ordinary / reply / retruth, as in Assignment 2 (quotes are in `quoted_post_id`). The creation time comes from the post id (Assignment 1). `original_post_id` is only filled for retruths whose original is in our files (about a third). `reposts_trump` = a retruth whose original is one of Donald Trump's own posts (user 27, and not one of his retruths of someone else's post). It's a lower bound, as Assignment 1 says. `has_copied_counters` = a retruth with any like, retruth or reply count above zero: a retruth row isn't liked itself, so its counters are its original's, copied over (the eight dominant rows have 31,340 likes each), and the events were generated from them. **Media** (W8, W16): `media_count` (files on the post), `media_kb` (their estimated size: JPG 400 KB, PNG 2 MB, GIF 10 MB; Assignment 16 counting every use) and `media_kb_first_use` (the size of the files the post is the first to use, by creation time; Assignment 16 counting each file once). They're empty for 2024 and ARFF posts, which have no media data. Ids merged in Assignment 1 are found through `post_id_map.csv`.
- **Hashtags** (W7, W16). `hashtag_count` is the number of distinct hashtags on the post, from its text plus the 2022 link table, lower-cased and without `#`.
- **Events.** One row per event in `events_clean.csv`. The acting user is -1 when unknown, and the author comes from the post. The date and hour keys are the US Eastern day and hour of the UTC `event_time` (L-07). An event with a placeholder date (`date_usable = 0`, D1) gets the unknown date and hour (-1, L-01). All the Assignment 1 flags are copied over. Each event also carries its post's category. `post_created` = 1 on a creation event that isn't a repeat (one per post, L2), and that row carries the post's media indicators (0 elsewhere). `media_known` = 1 when the post has media data (L-02), and `flags_key` = `is_repeat` + 2*`dominant_post` + 4*`post_created` + 8*`media_known` (L-09). The key `event_key` is the event's own `event_id`, as in the `_IS` copy.

## Checks done by the script

After writing, it reads every file back with `csv.reader` and checks that:

- the number of rows read equals the number written, and every row has the right number of fields (so texts with commas, quotes or line breaks came through fine)
- every foreign key value exists in its dimension file (13 checks, as in the schema)
- the keys are unique: `post_id`, `user_id`, `full_date`, `event_type_code`, `flags_key`, `event_key`, `event_id`
- `flags_key` follows its formula on every event, and every creation event carries its post's US Eastern date and hour

## Result of the run (30 Nov 2026, schema v6)

All checks passed in 183 s. No row skipped, and no user or post fell back to -1. `reposts_trump` = 32,923 retruths (same as Assignment 1); `has_copied_counters` = 5,963 retruths; media on 137,837 posts, empty (unknown) for 168,978 (2024 and ARFF); storage **72.5 GB counting every use, 52.0 GB counting each file once** (108,957 files); hashtags on 199,148 posts (21.4%). Users: 126 ids linked by `same_account_as`. Events: `post_created` on 2,418 creation events, 63.5% on the dominant posts, 50.0% repeats, `media_known` on 66.3%, and 1,742 with the unknown date and hour (the Assignment 1 placeholder dates). Details per table are in sections 4.1-4.9 of the notebook.

## Final check

We ran `Assignment7_check_dimensions.sql` again on the final database: every `_IS` dimension loaded from these files is identical to its `_python` twin (0 rows in only one copy).
