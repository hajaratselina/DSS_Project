# `cleaned/`: the files written by the notebooks

This folder holds the files that the notebooks of **Assignment 1** (cleaning) and **Assignment 2** (post categories) write. The original course files are never changed: everything here is new.

## What is in the repository

**In the submitted zip of Part 1** only this README, `categories.csv` and the hand-check files (`hand_check_*.csv`) are included; every other file here is rebuilt by Assignments 1 and 2 (root README, *Data*).


GitHub accepts files of up to 25 MB through the website, so the repository holds only part of the folder. Every file can be rebuilt by running the notebooks (order below). **The whole folder, as of the Assignment 1 re-run of 29 Nov, is also on the [team's shared drive](https://drive.google.com/drive/folders/1mXBPjIjr1SQ0orQcebYCW5Oom-sT_P4f?usp=sharing)** (CSVs only, without the zips), next to the course data folders (`ProjectData`, `truth_social`, `trump-truth-social-archive-main`, `TruthSocial_2024ElectionInitiative-main`) and `dw_csv`; none of these go to GitHub.

| In the repository | Files |
|---|---|
| **As CSV** | `categories.csv`, `mined_hashtags.csv`, `hand_check_sample.csv`, `hand_check_done.csv`, `hand_check_human_50.csv`, `hand_check_human_50_done.csv` (with the three readers' files `_DC`, `_SH`, `_LES`), `posts_arff_clean.csv`, `posts_arff_overlap.csv`, `post_id_map.csv`, `quotes_clean.csv`, `hashtag_items.csv`, `post_hashtags.csv`, `post_urls.csv`, `post_media.csv`, `post_hashtags_orphans.csv`, `post_urls_orphans.csv`, `post_media_orphans.csv`, `open_post_clusters.csv`, `text_mentions.csv`, `text_places.csv`, `text_emoji.csv` |
| **Zipped** (unzip into this folder before use) | `post_categories.zip`, `rule_labels.zip`, `users_clean.zip`, `follows_clean.zip`, `events_clean.zip` (rebuilt 1 Dec from the re-run of 29 Nov, which corrected 8 events) |
| **Not in the repository** (too large; rebuild with the notebooks) | `posts_clean.csv` (336 MB) and `post_text_fields.csv`, `text_hashtags.csv`, `text_urls.csv`, `url_items.csv`, `media_items.csv` (27–59 MB each) |

**To work on the warehouse without re-running everything:** unzip `post_categories.zip` (the category of every post) and use it with `categories.csv`. `posts_clean.csv` is needed for most queries: run `Assignment1_cleaning_posts.ipynb` to rebuild it, or take it from the shared drive.

All files are UTF-8 CSV with a header row. An empty cell means NULL. Flags are `0` / `1`. Times are UTC unless a column says otherwise (`stored_timestamp`, `source_event_time`).

**Read the texts with `keep_default_na=False`** in pandas. Otherwise a post whose text is "NA" or "null" becomes a missing value. Texts can contain line breaks inside quotes, so count rows with a CSV reader, not with `wc -l`.

---

## How to rebuild it

```
Assignment 1:  posts → ARFF → users → links/quotes → events → text fields
Assignment 2:  Part 1 (profile) → Part 2 (rules) → Part 3 (mining) → Part 4 (classifier)
```

Each notebook sets `PROJECT = Path("..")`, so it reads and writes `PROJECT / "cleaned"`. Before Part 4 of Assignment 2, copy `hand_check_sample.csv` and `hand_check_done.csv` from the `Assignment 2` folder of the repository into this folder.

---

## The key: `post_id`

Every post has one `post_id`. Truths posts keep the small id of `truths.csv`, and ARFF posts get new ids from 3,000,000. **Always join posts by `post_id`, never by `external_id` alone**: 1,525 pairs of posts share an `external_id`. A post is identified by `(author, external_id)`, and `post_id_map.csv` sends every dropped duplicate id to the post that was kept.

---

## Assignment 1: cleaning

### Posts

| File | Rows | Written by | What it holds |
|---|---|---|---|
| `posts_clean.csv` | 894,401 | `Assignment1_cleaning_posts` | One row per post of `truths.csv` (2022 and 2024 scrapes), after removing repeated ids. Ids and author: `post_id`, `external_id`, `author_id` (plus `author_recovered`, `columns_swapped` and other repair flags). Kind: `is_retruth`, `is_reply`. Time: `created_at_utc` from the id, `stored_timestamp` and `stored_time_zone` (US Eastern for 2022). The retruth's original: `original_post_id`, `original_in_file`. Counters: `like_count`, `retruth_count`, `reply_count`, with `counters_compressed` (2022 counters are `floor(original^0.8)`) and `likes_replies_reliable`. Text: `has_text`, `text_flag`, `text_clean` |
| `posts_arff_clean.csv` | 35,190 | `Assignment1_cleaning_arff` | Posts of `additional_truths.arff` (Trump's archive) that are not in `truths.csv`. Same columns plus `source = arff`; `post_id` from 3,000,000; scrape year 2026; counters on the platform's own scale (never mix them with the 2022 counters) |
| `posts_arff_overlap.csv` | 32 | `Assignment1_cleaning_arff` | Posts that are in both files: the ARFF counters and text kept apart, and which gaps of the truths post were filled from the ARFF |
| `post_id_map.csv` | 144,420 | `Assignment1_cleaning_posts` | `old_id` → `kept_id` for every dropped repeat, with the `reason` |

### Users and follows

| File | Rows | Written by | What it holds |
|---|---|---|---|
| `users_clean.csv` | 487,296 | `Assignment1_cleaning_users` | 21,955 profiled users and 465,341 stubs (users known only by id). Username and profile URL with flags, `created_month`, follower and following counts (`counts_unreliable`, `zero_zero`), scrape flags, `possible_duplicate`, and `added_by_cleaning` (authors that appear only in the posts) |
| `follows_clean.csv` | 4,002,016 | `Assignment1_cleaning_users` | `follower`, `followed`. Built from the following lists, which exist for 2,660 accounts only, so the graph is partial |

### Links, media, hashtags and quotes (2022 link tables)

| File | Rows | Written by | What it holds |
|---|---|---|---|
| `hashtag_items.csv` | 17,704 | `Assignment1_cleaning_links_quotes` | One row per distinct hashtag (`hashtag_key` = lower case) |
| `post_hashtags.csv` | 168,359 | same | `post_id`, `hashtag_key_id` |
| `url_items.csv` | 173,944 | same | One row per URL, with `domain` and `url_flag` |
| `post_urls.csv` | 220,692 | same | `post_id`, `url_id` |
| `media_items.csv` | 184,876 | same | One row per media file: URL, `file_extension`, `media_type`, `uploaded_at_utc` |
| `post_media.csv` | 155,188 | same | `post_id`, `media_id` |
| `post_*_orphans.csv` | 36,602 / 32,173 / 102,308 | same | Links whose `truth_id` matches no post (they are in the original release); kept apart, not loaded |
| `quotes_clean.csv` | 10,508 | same | Quoting post, quoted user and quoted post. `quoted_post_source` says where the quoted post was found: 2,035 in the truths posts, 328 only in the ARFF |

### Events

| File | Rows | Written by | What it holds |
|---|---|---|---|
| `events_clean.csv` | 716,643 | `Assignment1_cleaning_events` | One row per event: `event_type` (`CR` creation, `LI` like, `RET` retruth, `REP` reply), `post_id`, `user_id` (empty if unknown, `user_unknown = 1`). `event_time` in milliseconds; creations take the time of the post id (`time_from_post = 1`), and the source value is in `source_event_time`. `time_shape` names placeholder times; use `time_of_day_usable` and `date_usable` before any hour or date analysis. `is_repeat` marks repeated (type, post, user) events, which are flagged, not deleted. `dominant_post = 1` marks the nine copies of Trump's first post, which hold 63.5% of all events |

### Fields derived from the text (all 929,591 posts)

| File | Rows | Written by | What it holds |
|---|---|---|---|
| `post_text_fields.csv` | 929,591 | `Assignment1_cleaning_text_fields` | One row per post: length, words, and counts of hashtags, mentions, URLs, emoji, places, `!` and `?`; `uppercase_share`, `is_all_caps` |
| `text_hashtags.csv` | 1,491,949 | same | `post_id`, `hashtag_key` (from the text of every post) |
| `text_mentions.csv` | 195,940 | same | `post_id`, `mention` |
| `text_urls.csv` | 234,229 | same | `post_id`, `url`, `domain` |
| `text_emoji.csv` | 632,491 | same | `post_id`, `emoji` |
| `text_places.csv` | 102,588 | same | `post_id`, `place`, `place_type` (a small hand-made list: US states, countries, cities) |

For 2022 posts the hashtags exist twice: in the text tables and in the link tables. Use one source per query, or remove duplicates. Never add the two together.

---

## Assignment 2: post categories

| File | Rows | Written by | What it holds |
|---|---|---|---|
| **`categories.csv`** | 14 | Part 4 | **The category dimension:** `category_id`, `code`, `name`, `kind` (topic / reaction / other / no text), `definition`, `posts`, share |
| **`post_categories.csv`** | 929,591 | Part 4 | **One category per post:** `post_id`, `category_id`, `category`, `category_source` (rule, rule+model, model, model+cluster hint, mined hashtag, default), `confidence`, `model_probability` |
| `rule_labels.csv` | 929,591 | Part 2 | The rule label of every post, its points, the runner-up and its points, the margin, `rule_confidence`, `community_override` |
| `mined_hashtags.csv` | 27 | Part 3 | Hashtag ⇒ category rules found by association rules (confidence, lift, open posts reached) |
| `open_post_clusters.csv` | 260,345 | Part 3 | For every post no rule fits: K-Means `cluster`, `cluster_hint`, `same_text_count` (copies of the text), `cluster_words` |
| `hand_check_sample.csv` | 200 | Part 4 (first run); kept | The posts of the hand check: group (`stratum`), group size (`stratum_posts`), label of the first run, text |
| `hand_check_done.csv` | 208 | Claude, by hand | Claude's preliminary reading (not a human validation): `post_id`, `assigned` (the label read), `fits` (yes / unclear / no), `better` |
| `hand_check_human_50.csv` | 50 | Part 4 | 10 posts per group for the human check; `fits` and `better` empty |
| `hand_check_human_50_done.csv` | 50 | the team, by hand | The settled result of the three readers' blind checks (`hand_check_human_50_DC.csv`, `_SH.csv`, `_LES.csv`) |

The 14 categories: 1 Election and January 6 · 2 Campaign and candidates · 3 Biden, Democrats and the left · 4 Justice, FBI and conspiracy theories · 5 Foreign affairs and war · 6 Economy, energy and border · 7 COVID and health · 8 Faith, family and social issues · 9 Media, news links and big tech · 10 Culture, sports and entertainment · 11 Community and greetings · 12 Reactions · 13 Other (general comment) · 14 No text / media only.

---

## What the warehouse takes from here (Assignment 3 onwards)

- **Posts:** `posts_clean.csv` + `posts_arff_clean.csv` (keep a source column; do not mix their counters), with `category_id` from `post_categories.csv`.
- **Categories:** `categories.csv`.
- **Users:** `users_clean.csv`; follows from `follows_clean.csv` if needed.
- **Events:** `events_clean.csv` (the provided sample, for the `_python` copy), with the flags `date_usable`, `time_of_day_usable`, `is_repeat` and `dominant_post`. Measures use all events as given: repeats are counted and only flagged; Assignments 9–11 also give a comparison without the retruths with copied counters, the dominant posts among them (L-13). Assignments 7–21 use the server's full events table (`DECISIONS.md` D4a, D4b, D6).
- **Hashtags and media:** not loaded as tables. Assignment 4 turns them into indicators per post (`hashtag_count` from the text hashtags plus the 2022 link table, without duplicates; `media_count`, `media_kb`, `media_kb_first_use` from `post_media.csv` and `media_items.csv`). URLs are not loaded.
- The intermediate files of Assignment 2 (`rule_labels.csv`, `mined_hashtags.csv`, `open_post_clusters.csv`, `hand_check_*`) are not loaded.
