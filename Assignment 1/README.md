# Assignment 1: Data preparation and cleaning

**Project:** Truth Social Events Data Warehouse, Decision Support Systems (801AA), Module II, University of Pisa

**In short:** we looked at every source file, found what needed fixing, and wrote cleaned copies. We end up with 929,591 posts (894,401 from `truths.csv` + 35,190 from the ARFF), 487,296 users and 716,643 sample events. The three things that matter most later on are the counters copied onto retruths, the placeholder event dates, and posts that were scraped more than once (we merged those; `post_id_map.csv` maps the 144,420 old ids to the post we kept). We flag these problems and measure them, but we don't delete anything.

There are 12 notebooks here: six look at the source files and six clean them. They're all saved with their outputs, so you can read the results without running anything.

---

## 1. What's in this folder

### Profiling notebooks (they only read the sources)

| Notebook | Source | What it looks at |
|---|---|---|
| `Assignment1_truths_csv.ipynb` | `truths.csv` | Posts: keys, texts, times, counters, retruths, 2022 vs 2024 scrape |
| `Assignment1_users_xml.ipynb` | `users.xml`, `follows.json` | Users, stubs, usernames, the follow graph |
| `Assignment1_subsample_events_xml.ipynb` | `subsample_events.xml` | Events: types, users, timestamps, repeats |
| `Assignment1_JSON_files.ipynb` | JSON link tables | Hashtags, URLs, media, quotes, retruth originals |
| `Assignment1_additional_truths_arff.ipynb` | `additional_truths.arff` | The extra ARFF posts and how they relate to `truths.csv` |
| `Assignment1_crossfile_checks.ipynb` | all files | Keys, authors, events, link tables, quotes and follows checked across files; ends with a table of what we found and what we decided |

### Cleaning notebooks (they write new files and never touch the originals)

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

1. The notebooks expect this layout: a project folder with `ProjectData/` (the course files), `cleaned/` (for the outputs), `truth_social/` (the original Zenodo files, only used for comparisons), `trump-truth-social-archive-main/` (only for the ARFF comparison) and this folder. Each notebook sets `PROJECT = Path("..")`; if your layout is different, change that line.
2. The profiling notebooks can run in any order.
3. The cleaning notebooks have to run in this order, since each one reads what the previous ones wrote:

```
posts  →  ARFF  →  users  →  links/quotes  →  events  →  text fields
```

We only use the Python standard library (no pandas), so the same code works again in Assignments 4-6.

---

## 3. Results at a glance

| Item | Result |
|---|---|
| Posts after cleaning (`truths.csv`) | 894,401 (from 1,038,821 distinct ids) |
| New posts from the ARFF file | 35,190 (another 32 overlap with `truths.csv`) |
| All posts together | 929,591 |
| Users | 487,296 (21,955 profiled, 465,341 stubs) |
| Follow edges | 4,002,016 |
| Events | 716,643 (63.5% on nine copies of one post, flagged `dominant_post`) |
| Hashtags / mentions / URLs / emoji / places found in texts | 1,491,949 / 195,940 / 234,229 / 632,491 / 102,588 |

What the cleaning does:

- **Posts:** fixes rows where `external_id` and `url` were swapped, gets back 145 missing authors from the link, merges posts that were scraped more than once (`post_id_map.csv` keeps old -> new ids), and turns placeholders (`0`, `-1`, empty, `<`) into NULL with a flag.
- **ARFF:** its posts are added as new posts with `source = arff`.
- **Users:** `-1` becomes NULL, stubs are kept and flagged, four missing authors get a stub row, duplicate follow pairs are dropped.
- **Events:** every event points to the `post_id` we kept for its post, user `-1` becomes NULL, odd timestamps are labelled in a `time_shape` column, and repeated events are flagged `is_repeat`. Creation events take their time from the post id, because their stored time was the post's own stored time (US Eastern for 2022). When the date itself is wrong (1,462 end-of-day and 280 capped events), we set `date_usable = 0`. The nine posts with 63.5% of the events are all Trump's first post, "I'M BACK! #COVFEFE" (once in the ARFF, eight times as retruth rows in `truths.csv`). We flag them `dominant_post` and keep them.
- **Text fields:** we pull hashtags, mentions, URLs, emoji and places out of the text of every post.

---

## 4. Assumptions

The instructors left these choices to each group, as long as we state them in the report. Each one is a rule in [`DECISIONS.md`](../DECISIONS.md) (its code is in brackets), and anything changed after 28 Nov is explained in [`DECISION_LOG.md`](../DECISION_LOG.md). When a choice affects the data we flag it rather than delete it, and the original files stay as they are (cleaned files go in their own folder).

**Identity and keys**
- A post is identified by `(author, external_id)`. We always join on `post_id`, never on `external_id` alone, since 1,525 ids are shared by two posts. The 70 pairs of ordinary posts that share an `external_id` stay as separate posts.
- When a post was scraped more than once, we keep the copy with usable text, then one with a known time of day, then the latest scrape, then the smallest id.
- Stub users (every attribute `-1`) stay, because they show up as authors, follow targets and event users.
- The four authors we added (97, 1173, 6364, 7838) keep their own ids, with `same_account_as` pointing to their twin. In the warehouse we do the same for every set of user ids with exactly the same username (204 ids under 78 usernames, 126 of them linked; W5, L-10). Usernames that differ only in letter case (5 pairs, plus `cpac`) are flagged, not merged.

**Time** (D1, D2)
- A post's creation time comes from its id (`id >> 16` gives milliseconds, UTC).
- The 2022 scrape stores times in US Eastern time. Nobody documents this; we worked it out.
- For a retruth row, the stored time is the time of the *original* post. Again our inference, and it holds for 92.4% of the cases we could check.
- Creation events carry their post's stored time (US Eastern for 2022, 4-5 hours before the id time; the original's time for retruths), so we take their time from the post id instead (UTC). We don't convert the time zone of the other events here: only 0.11% of them come before their (non-retruth) post, which is too few to tell the zone.
- Odd timestamps (end of day, midnight, `17:29:00`, `2026-09-20 13:59:59.999`) are kept and labelled in `time_shape`. `17:29:00` is the stored time of Trump's first post. `2026-09-20 13:59:59.999` is a single fixed value (the ARFF's `time_scraped`), not the end of the observation window. End-of-day events are dated the day before their post, so their date can't be used either. In total **1,742 events get `date_usable = 0`**: they stay in every count but are left out of time-based queries. In the warehouse they get the unknown date and hour (-1), and so do the server's likes, retruths and replies at exact midnight (L-01).
- The warehouse's date and hour keys are in US Eastern time, the platform's home zone. The stored times stay in UTC (D2, L-07).
- Likes, retruths and replies are spread almost evenly over the hours (every hour within 1.5% of the mean), so the night-day score of Assignment 8 doesn't say much for likes.

**Events**
- Likes are the `LI` events. `like_count` stays on the post, only to compare with (D3).
- User `-1` means unknown, so it becomes NULL.
- **Repeated events** (same type, post and user) are counted as they are and flagged `is_repeat` (D4b). The events were generated from the posts' counters, so dropping repeats would break the match with `like_count`. Results that rank or compare users (Assignments 8, 11, 12, 15) are also given **without repeats**. In the sample, 97.7% of the repeats are on the nine dominant posts.
- **The nine dominant posts** (Trump's first post and its eight retruth rows) are kept and flagged `dominant_post` (D4a). Main results use all events. On the server these posts hold about 1% of them. Since 3 Dec (L-13), the comparison in Assignments 9-11 leaves out **every retruth with copied counters** (`has_copied_counters`, 5,756 posts from 2022 with 26.6% of the likes that have a known date), which includes the dominant posts.
- The sample we were given also has ARFF events, but Assignments 7-21 only use the server's events, 2022-2024 (D6).

**Counters and sources**
- The 2022 counters in `truths.csv` were compressed as `floor(original ^ 0.8)`, and the events match them. We leave the counters as they are and never rebuild them from events. The ARFF counters aren't compressed, so we never mix counters from different sources (W3).
- We don't know how the 277,911 posts of 2024 were sampled, so their like and reply counters are weak indicators (we say so in the report).
- We only use the course files, not the original Zenodo tables (D5). That leaves 153,338 retruths with an unresolved original, and the 6,133 self-retruths without one.

**ARFF**
- We take the ARFF to be a later copy of the same public archive. Its posts become new posts with `source = arff`, new `post_id` values from 3,000,000, and scrape year 2026 (our assumption).

**Texts**
- Hashtags, mentions, URLs, emoji and places come from the post text. We keep the 2022 link tables as a second source: hashtags agree for 92% of posts, and the link tables also have preview-card URLs that aren't in the text. The warehouse counts the hashtags from the text plus the link table, without duplicates (W7). URLs aren't loaded (W9).
- The place list is small and hand-made: 48 US states, DC, Puerto Rico, 83 countries and 50 cities. We left out ambiguous names.

**Project text**
- Assignment 4 is where the CSV files come from (fixed in the November text). "Cumulative" in Assignment 9 means a running total (Q9). The trending factor in Assignment 11 is (trending - flopping) / (trending + flopping) (Q11). "Season" in Assignment 18 is the meteorological season, with a season-year (W10).

### Small things we left as they are
- 8,145 quotes have no quoted post in either file; 5 quote times and 6 `quoted_user` values don't fit.
- `utm_*` parameters in URLs aren't removed.
- ARFF links are shortened (`links.truthsocial.com`), so we don't know the real domain for those posts.
- We don't detect the language, and we don't use any external or spatial data.
- 992 of the 3,424 users flagged as fully scraped have no following list (same in the original release).
- 82 pairs of texts that differ, and 3 of the `<` texts shared with the ARFF, stay unusable.

---

## 5. Final check

The notebooks check their own output as they run (`Assignment1_crossfile_checks.ipynb`). We ran the warehouse checks of Assignment 7 again on the final database. Everything from this folder is in the warehouse: 929,591 posts and 487,296 users (plus one unknown member each) in both copies, and the 716,643 sample events in `FACT_EVENTS_python`. Nothing changed from the results above.

## 6. Sources

- Gerard et al. 2023, *Truth Social dataset*: https://arxiv.org/pdf/2303.11240
- Zenodo release, readme and tables: https://zenodo.org/records/7531625
- Shah et al. 2024: https://arxiv.org/html/2411.01330v1
- 2024 election collection (kashish-s): https://github.com/kashish-s/TruthSocial_2024ElectionInitiative
- Trump Truth Social archive (stiles): https://github.com/stiles/trump-truth-social-archive
