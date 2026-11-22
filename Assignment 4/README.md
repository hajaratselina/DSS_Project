# Assignment 4 · One CSV per warehouse table

`Assignment4_split_csv.ipynb` (the notebook, with explanations and the results of the run) and `Assignment4_split_csv.py` (the same code as a command-line script) turn the cleaned data of Assignments 1 and 2 into one CSV per table of the warehouse schema of Assignment 3. The same CSVs fill both copies of the warehouse: the `_python` tables (Assignment 5, Python) and the dimensions of the `_IS` tables (Assignment 7, SSIS).

**Standard library only** (no pandas-like packages, as the project requires), Python 3.9 or newer.

## How to run

The script expects the usual project layout:

```
Project/
├── cleaned/            input: the files written by Assignments 1 and 2
├── dw_csv/             output: created by the script
└── Assignment 4/
    ├── Assignment4_split_csv.ipynb
    └── Assignment4_split_csv.py
```

In Jupyter: open the notebook and run all cells (*Restart & Run All*). Or from the folder `Assignment 4`:

```
python Assignment4_split_csv.py
```

With other folders: `python Assignment4_split_csv.py --cleaned PATH --out PATH`. A full run takes about 3 minutes and about 1 GB of memory. The script prints the rows written per table, a few counts (for example how many retruths repost Trump), and the result of its checks; it ends with `all checks passed`.

**Input files** (folder `cleaned`): `posts_clean.csv`, `posts_arff_clean.csv`, `post_id_map.csv`, `users_clean.csv`, `events_clean.csv`, `categories.csv`, `post_categories.csv`, `media_items.csv`, `post_media.csv`, `text_hashtags.csv`, `post_hashtags.csv`, `hashtag_items.csv`, `quotes_clean.csv`.

`dw_csv` is not in the repository (too large); anyone can rebuild it with the script.

## Output

| File | Table | Rows (run of 22 Nov) | Notes |
|---|---|---|---|
| `dim_date.csv` | `DIM_DATE` | 1,690 (2022-02-08 to 2026-09-24) + unknown | meteorological season; `season_year` counts December with the next winter |
| `dim_time.csv` | `DIM_TIME` | 24 + unknown | night = 20:00–07:59 |
| `dim_event_type.csv` | `DIM_EVENT_TYPE` | 4 | `CR`, `LI`, `RET`, `REP` (the server's codes) |
| `dim_category.csv` | `DIM_CATEGORY` | 14 + unknown | key = the category id 1–14 of Assignment 2 |
| `dim_user.csv` | `DIM_USER` | 487,296 + unknown | `same_account_as` for the 4 twin accounts |
| `dim_post.csv` | `DIM_POST` | 929,591 + unknown | truths and ARFF posts; category, creation time, retruth original, `reposts_trump`, counters, flags |
| `dim_media.csv` | `DIM_MEDIA` | 184,876 | one row per distinct file; JPG (jpg and jpeg) 400 KB, PNG 2 MB, GIF 10 MB |
| `bridge_post_media.csv` | `BRIDGE_POST_MEDIA` | 155,188 | 2022 posts only |
| `dim_hashtag.csv` | `DIM_HASHTAG` | 71,962 | lower case, without `#` |
| `bridge_post_hashtag.csv` | `BRIDGE_POST_HASHTAG` | 1,500,400 | `found_in` = text / link / both |
| `fact_events.csv` | `FACT_EVENTS_python` | 716,643 | the events sample; `FACT_EVENTS_IS` is loaded from the server by SSIS instead |

## Rules the script follows

All of them are in [`../DECISIONS.md`](../DECISIONS.md).

- **Keys** (W11, W14). Surrogate keys are generated here: 1, 2, 3 … in the order of the input files (category keys are the category ids). Every dimension that can be missing has an **unknown member with key −1**, written as its first row, so every foreign key has a value.
- **File format** (L5). UTF-8 without BOM, comma delimiter, values with a comma, quote or line break enclosed in `"`, one header row, empty field = NULL, dates `YYYY-MM-DD`, times `YYYY-MM-DD HH:MM:SS.fff` (UTC), flags 0/1.
- **Posts.** `post_kind` is ordinary / reply / retruth, as in Assignment 2 (quotes are in `quoted_post_id`). The creation time comes from the post id (Assignment 1). `original_post_id` is filled only for retruths whose original is in our files (about a third). `reposts_trump` = a retruth whose original is one of Donald Trump's own posts (user 27, and not one of his retruths of someone else's post): a lower bound, as stated in Assignment 1. `has_copied_counters` = a retruth with any like, retruth or reply count above zero: a retruth row is not liked itself, so its counters are its original's, copied over (the eight dominant rows carry 31,340 likes each), and the events were generated from them. `has_media` is 1/0 for 2022 posts and empty for 2024 and ARFF posts, which have no media data (W8). Ids merged in Assignment 1 are found through `post_id_map.csv`.
- **Hashtags** (W7). The hashtags read from the text of every post, plus the 2022 link table for what the text missed; lower-cased and without `#`, because the database compares text without regard to case (`MAGA` = `maga`).
- **Events.** One row per event of `events_clean.csv`. The acting user is −1 when unknown. The author comes from the post. The date is kept even when it is a placeholder (`date_usable = 0`, D1); the hour is −1 when the time of day is not usable. All flags of Assignment 1 are copied.

## Checks done by the script

After writing, every file is read back with `csv.reader` and checked:

- the number of rows read equals the number written, and every row has the right number of fields (texts with commas, quotes or line breaks survived)
- every foreign key value exists in its dimension file (15 checks, as in the schema)
- the natural keys are unique: `post_id`, `user_id`, `media_id`, `hashtag` (without regard to case), `full_date`, `event_type_code`, `event_id`

The script exits with an error code if a check fails.

## Result of the run (22 Nov 2026)

All checks passed in 178 s; no row skipped, no user or post fell back to −1. `reposts_trump` = 32,923 retruths (= Assignment 1); `has_copied_counters` = 5,963 retruths; `has_media` = 1 for 137,837 posts, empty for 168,978 (2024 and ARFF); 108,957 of the 184,876 media files are used by a post; hashtags on 199,148 posts (21.4%); events: 63.5% on the dominant posts, 50.0% repeats, 1,742 placeholder dates. Details per table: sections 4.1–4.9 of the notebook.
