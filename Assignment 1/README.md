# Assignment 1: Data Preparation and Cleaning

**Project:** Truth Social Events Data Warehouse · Decision Support Systems (801AA), Module II · University of Pisa

**In short:** what is in the data, and what must be fixed before loading it. The notebooks profile and clean every source: 929,591 posts (894,401 truths + 35,190 ARFF), 487,296 users, 716,643 sample events. The issues with the largest effect on the results are the counters copied onto retruths, the placeholder event dates and the repeated post ids (re-scraped copies merged into one post; the 144,420 old ids in `post_id_map.csv` point to the kept post); each is flagged and measured, nothing is deleted.

This folder holds the 12 Jupyter notebooks of Assignment 1. Six of them profile the source files, and six clean them. Every notebook is saved with its outputs, so the results can be read without re-running anything.

---

## 1. What is in this folder

### Profiling notebooks (read the sources, change nothing)

| Notebook | Source | What it does |
|---|---|---|
| `Assignment1_truths_csv.ipynb` | `truths.csv` | Posts: keys, texts, times, counters, retruths, 2022 vs 2024 scrape |
| `Assignment1_users_xml.ipynb` | `users.xml`, `follows.json` | Users, stubs, usernames, follow graph |
| `Assignment1_subsample_events_xml.ipynb` | `subsample_events.xml` | Events: types, users, timestamps, repeats |
| `Assignment1_JSON_files.ipynb` | JSON link tables | Hashtags, URLs, media, quotes, retruth originals |
| `Assignment1_additional_truths_arff.ipynb` | `additional_truths.arff` | Extra posts of the ARFF file and how they relate to `truths.csv` |
| `Assignment1_crossfile_checks.ipynb` | all files | Keys, authors, events, link tables, quotes, follows checked **across** files; ends with a summary table of findings and decisions |

### Cleaning notebooks (write new files, originals are never modified)

| Notebook | Output files (in `cleaned/`) |
|---|---|
| `Assignment1_cleaning_posts.ipynb` | `posts_clean.csv`, `post_id_map.csv` |
| `Assignment1_cleaning_arff.ipynb` | `posts_arff_clean.csv`, `posts_arff_overlap.csv` |
| `Assignment1_cleaning_users.ipynb` | `users_clean.csv`, `follows_clean.csv` |
| `Assignment1_cleaning_links_quotes.ipynb` | cleaned hashtag / URL / media link files, `quotes_clean.csv` |
| `Assignment1_cleaning_events.ipynb` | `events_clean.csv` |
| `Assignment1_cleaning_text_fields.ipynb` | `post_text_fields.csv`, `text_hashtags.csv`, `text_mentions.csv`, `text_urls.csv`, `text_emoji.csv`, `text_places.csv` |

---

## 2. How to run

1. Keep this layout: a project folder with `ProjectData/` (the course files), `cleaned/` (created for the outputs), `truth_social/` (the original Zenodo files, only for the comparisons), `trump-truth-social-archive-main/` (only for the ARFF comparison) and the folder of this assignment. Each notebook sets `PROJECT = Path("..")`, the parent of the notebook's folder; change that one line if your layout differs.
2. The profiling notebooks can be run in any order.
3. **Run the cleaning notebooks in this order**, because each one reads files written by the earlier ones:

```
posts  →  ARFF  →  users  →  links/quotes  →  events  →  text fields
```

Only the Python standard library is used (no pandas or similar), so the code can be reused in Assignments 4–6.

---

## 3. Results at a glance

| Item | Result |
|---|---|
| Posts after cleaning (`truths.csv`) | 894,401 (from 1,038,821 distinct ids) |
| New posts from the ARFF file | 35,190 (32 more posts overlap with `truths.csv`) |
| All posts together | 929,591 |
| Users | 487,296 (21,955 profiled, 465,341 stubs) |
| Follow edges | 4,002,016 |
| Events | 716,643 (63.5% on nine copies of one post, flagged `dominant_post`) |
| Hashtags / mentions / URLs / emoji / places found in texts | 1,491,949 / 195,940 / 234,229 / 632,491 / 102,588 |

The main cleaning steps are:

- **Posts:** repaired rows where `external_id` and `url` were swapped, recovered 145 missing authors from the link, merged re-scraped copies of the same post (`post_id_map.csv` keeps the old → new ids), turned placeholders (`0`, `-1`, empty, `<`) into NULL with a flag.
- **ARFF:** added as new posts with `source = arff`.
- **Users:** `-1` becomes NULL, stubs are kept and flagged, four missing authors get a stub row, repeated follow pairs are dropped.
- **Events:** one `post_id` for all events, user `-1` becomes NULL, placeholder times are named in a `time_shape` column, repeated events are flagged with `is_repeat`. Creation events take their time from the post id (their source time was the stored time of the post, US Eastern for 2022). Events whose **date** is wrong too (1,462 end-of-day, 280 capped) get `date_usable = 0`. The nine posts that hold 63.5% of the events (Trump's first post, "I'M BACK! #COVFEFE", in the ARFF and as eight retruth rows in `truths.csv`) are flagged `dominant_post`; nothing is deleted.
- **Text fields:** hashtags, mentions, URLs, emoji and places are derived from the post text for all posts.

---

## 4. Assumptions

The instructors asked each group to decide these points itself and to state them in the report. Each one is a rule in [`DECISIONS.md`](../DECISIONS.md) (code in brackets); changes since 28 Nov are explained in [`DECISION_LOG.md`](../DECISION_LOG.md). Where a choice changes data, the data is flagged, not deleted, and the originals are never modified (cleaned files go to a separate folder).

**Identity and keys**
- A post is identified by `(author, external_id)`. We always join on `post_id`, never on `external_id` alone (1,525 ids are shared by two posts); the 70 pairs of ordinary posts sharing an `external_id` stay separate posts.
- If a post was scraped several times, we keep the copy with usable text, then a known time of day, then the latest scrape, then the smallest id.
- Stub users (all attributes `-1`) are kept, because they appear as authors, follow targets and event users.
- The four added authors (97, 1173, 6364, 7838) are kept as separate ids, with `same_account_as` pointing to their twin; in the warehouse every group of user ids with exactly the same username is linked this way (204 ids under 78 usernames, 126 of them linked; W5, L-10). Case-only username pairs (5, plus `cpac`) are flagged, not merged.

**Time** (D1, D2)
- The creation time of a post comes from its id (`id >> 16` gives milliseconds, UTC).
- The 2022 scrape stores times in US Eastern time (our inference, nobody documents it).
- The stored time of a retruth row is the time of the *original* post (our inference, true for 92.4% of the checkable cases).
- Creation events carry the stored time of their post (US Eastern for 2022 posts, 4–5 hours before the id time; the original's time for retruth rows), so their time is taken from the post id (UTC). The other events get **no** time-zone conversion here: only 0.11% of them precede their (non-retruth) post, too few to tell the zone.
- The unusual timestamps (end of day, midnight, `17:29:00`, `2026-09-20 13:59:59.999`) are kept and labelled in `time_shape`. `17:29:00` is the stored time of Trump's first post; `2026-09-20 13:59:59.999` is one fixed value (the `time_scraped` of the ARFF), not the end of the observation window. End-of-day events are dated the day before their post, so their date is not usable either: **1,742 events get `date_usable = 0`**, stay in every count and are left out of time-based queries. In the warehouse they get the unknown date and hour (−1), as do the server's likes, retruths and replies at exact midnight (L-01).
- The warehouse's date and hour keys are in US Eastern time, the platform's home zone; the stored times stay UTC (D2, L-07).
- Event hours of likes, retruths and replies are flat (every hour within 1.5% of the mean), so the night–day score of Assignment 8 carries little information for likes.

**Events**
- Likes are the `LI` events; `like_count` stays a post attribute, for comparison only (D3).
- User `-1` means unknown and becomes NULL.
- **Repeated events** (same type, post, user) are counted as given and flagged with `is_repeat` (D4b): the events were generated from the posts' counters, so dropping repeats would break the match with `like_count`. Results that rank or compare users (Assignments 8, 11, 12, 15) are also shown **without repeats**. In the sample, 97.7% of the repeats are on the nine dominant posts.
- **The nine dominant posts** (Trump's first post and its eight retruth rows) are kept and flagged with `dominant_post` (D4a). Main results use all events. On the server they hold about 1% of the events. Since 3 Dec (L-13) the comparison of Assignments 9–11 leaves out **every retruth with copied counters** (`has_copied_counters`, 5,756 posts of 2022 with 26.6% of the likes with a known date), the dominant posts among them.
- The provided sample also holds ARFF events; Assignments 7–21 use only the server's events, 2022–2024 (D6).

**Counters and sources**
- The 2022 counters in `truths.csv` were compressed as `floor(original ^ 0.8)`, and the events agree with them. We keep the counters as they are and never rebuild them from events. ARFF counters are not compressed, so counters from different sources are never mixed (W3).
- How the 277,911 posts of 2024 were drawn is not documented; their like and reply counters are weak indicators (stated in the report).
- Only the course files are used, not the original Zenodo tables (D5): 153,338 retruths keep an unresolved original, and the 6,133 self-retruths keep no original.

**ARFF**
- The ARFF is a later copy of the same public archive (our inference). Its posts are new posts with `source = arff`, new `post_id` values from 3,000,000, and scrape year 2026 (our assumption).

**Texts**
- Hashtags, mentions, URLs, emoji and places come from the post text. The 2022 link tables are kept as a second source (hashtags agree for 92% of posts; the link tables also hold preview-card URLs that are not in the text). The warehouse counts the hashtags of the text plus the link table, without duplicates (W7); URLs are not loaded (W9).
- The place list is small and made by hand: 48 US states, DC, Puerto Rico, 83 countries and 50 cities. Ambiguous names are left out.

**Project text**
- Assignment 4 is the source of the CSV files (fixed in the November text); "cumulative" (Assignment 9) is a running total (Q9); the trending factor (Assignment 11) is (trending − flopping) / (trending + flopping) (Q11); "season" (Assignment 18) is the meteorological season with a season-year (W10).

### Small items, left as they are
- 8,145 quotes have no quoted post in either file; 5 quote times and 6 `quoted_user` values do not fit.
- `utm_*` parameters in URLs are not removed.
- ARFF links are shortened (`links.truthsocial.com`), so the real domain is unknown for those posts.
- Language is not derived; no external or spatial data is used.
- 992 of 3,424 users flagged as fully scraped have no following list (same in the original release).
- 82 differing text pairs, and 3 of the `<` texts shared with the ARFF stay unusable.

---

## 5. Sources

- Gerard et al. 2023, *Truth Social dataset*: https://arxiv.org/pdf/2303.11240
- Zenodo release, readme and tables: https://zenodo.org/records/7531625
- Shah et al. 2024: https://arxiv.org/html/2411.01330v1
- 2024 election collection (kashish-s): https://github.com/kashish-s/TruthSocial_2024ElectionInitiative
- Trump Truth Social archive (stiles): https://github.com/stiles/trump-truth-social-archive
