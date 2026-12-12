# Assignment 10: Average likes of each category against all the others (SSIS)

**The question:** for each category, the ratio between the average number of likes of the category and the average number of likes across all the other categories.

**In short:** Election's posts get 2.13 times the average likes of the other categories' posts, Media 1.69, Justice 1.60 ... Culture 0.53, Reactions 0.35. No text's 9.26 drops to 0.93 without the retruths with copied counters. 14 rows, the same as the SQL check.

**How we read it** (`DECISIONS.md` Q10, `DECISION_LOG.md` L-14):
- **The average is per post:** the category's likes divided by its posts. **Every post counts, even one with no likes**, so a category doesn't look better by leaving its unliked posts out.
- **Likes** are the `LI` events on the category's posts (`FACT_EVENTS.category_key`, the post's category on every event). We count repeated likes as they are (D3, D4b), as in Assignments 8 and 9.
- **Posts** are the category's posts created: `post_created = 1`, a `CR` event that isn't a repeat, retruths included (L2), the same posts as Assignment 9 (890,277 on the server).
- **Every date:** the question has no time in it, so all likes count, including the 425,001 with an unknown date (L-01) that Assignment 9 had to leave out of its months. `Assignment10_check.sql` C4 gives the known-date reading, which ties to Assignment 9's October 2024 figures.
- **We pool "all the other categories":** their likes added up, divided by their posts added up. That's the average likes of a post outside the category, and it weighs each category by its posts (DSS I, Appendix B.4: an average over a group is the sum over the number of units, not the mean of averages). C4 gives the plain mean of the other 13 averages for the report.
- **The unknown category (-1)** has no posts and no likes on the server (C1). The package leaves it out explicitly.
- **Retruths with copied counters** (D4a, L-13): the main columns count every event. The `_nc` columns give the same figures without the posts with `has_copied_counters = 1` (their likes and the posts themselves), in the same file, so the report can show both side by side.
- **We only use the server's events** (clarification sheet): the main result is on `FACT_EVENTS_IS`, and the same package on `FACT_EVENTS_python` gives the sample's result to check by hand.

## Files

| File | What it is |
|---|---|
| `Assignment10_SSIS/` | the SSIS project: `CategoryAverage_IS.dtsx` (full table), `CategoryAverage_python.dtsx` (sample), the shared connection `DW.conmgr`, the project parameter `OutputFolder` (`Project.params`) |
| `results/category_average_IS.csv` | the result on the full table: one row per category (14 rows) |
| `results/category_average_python.csv` | the same on the sample |
| `results/expected_category_average_python.csv` | the sample's result computed in Python from `dw_csv` (the files Assignment 5 loaded), to compare with the package's file |
| `Assignment10_check.sql` | read-only: coverage (C1), the whole result again with `GROUP BY` and `SUM(...) OVER ()` (C2), a spot check with plain counts (C3), other readings for the report (C4), how the likes are spread over the posts (C5) |

**Output columns** (one row per category):
- `category_key, category_code, category_name`;
- `posts, likes, avg_likes` (= likes / posts);
- `other_posts, other_likes, avg_likes_others` (= other_likes / other_posts, all the other categories together);
- `ratio` = avg_likes / avg_likes_others;
- the same seven figures with `_nc`: without the retruths with copied counters.

Averages and ratios have 4 decimals, rounded half up (L-11). The ratio is computed from the counts, not from the rounded averages. A value is empty if its denominator is 0 (that doesn't happen in either copy). The tables below round the exact values to 2 decimals. Rounding the file's 4-decimal values a second time would give 44.09, 1.61 and 0.54 for Media's average and the ratios of Justice and Culture (44.0850, 1.6050 and 0.5350 in the file; exactly 44.08496, 1.60499 and 0.53497).

## The data flow (both packages, data flow "Category average")

```
OLE DB Source (4 fact columns) → Lookup Event type → Derived Column "Counters" → Conditional Split "Keep"
→ Lookup Post → Derived Column "Without copied counters" → Aggregate "Per category" → Multicast "Copies"
   ├─ Aggregate "All categories" → Derived Column "Join key totals" → Sort "Sort totals" ──────┐
   └─ Derived Column "Join key categories" → Sort "Sort categories" ──────────────────────────┴→ Merge Join "With the totals"
→ Derived Column "Averages" → Lookup Category → Sort "Order" → Flat File "Results"
```

1. **Source:** `category_key, post_key, event_type_key, post_created` from the fact table. That's the only SQL in the flow, with no filter and no logic.
2. **Counters** (after the event-type Lookup): `likes = event_type_code == "LI" ? 1 : 0` and `posts = post_created ? 1 : 0`, as Assignment 9.
3. **Keep:** `(likes + posts) > 0 && category_key != -1`, so retruth and reply events drop out. No date condition: every like counts.
4. **Post** (Lookup on `DIM_POST`) adds `has_copied_counters`. **Without copied counters** (Derived Column) sets `likes_nc = has_copied_counters ? 0 : likes` and `posts_nc` the same way, so both results travel in one flow.
5. **Per category** (Aggregate) groups by `category_key` and sums the four counters: 14 rows.
6. **The other categories without a subquery:** a category's "others" are all categories minus itself, so the flow needs the totals beside every row:
   - the **Multicast** makes two copies of the 14 rows;
   - **All categories** is an Aggregate with no group-by column, which gives one row with the four totals;
   - both copies get the constant `join_key = 1` and are **Sorted** on it (Merge Join needs sorted inputs, lab lessons 10-11);
   - the **Merge Join** (inner) on the constant key puts the totals on every category row. It's the same trick as Assignment 9, here pairing 14 rows with 1.
7. **Averages** (Derived Column): `other_posts = total_posts - posts`, `other_likes = total_likes - likes`, the two averages, and `ratio = (likes × other_posts) / (posts × other_likes)`, each rounded to `DT_NUMERIC(18,4)` and empty when a denominator is 0. The same for the `_nc` columns.
8. **Category** (Lookup) adds the code and the name. **Order** (Sort) orders by category. **Results** writes a UTF-8 CSV with a header and the `"` qualifier. The path is `@[$Project::OutputFolder] + "\\category_average_IS.csv"` (or `_python`).

The heavy part is steps 1-5 on 39.5 million rows (the Lookup on `DIM_POST` caches its 929,592 keys, as in Assignment 7). After the Aggregate there are only 14 rows, so the blocking Sorts and the Merge Join cost nothing.

## Running it
1. Open `Assignment10_SSIS/Assignment10_SSIS.slnx` in Visual Studio (*SQL Server Integration Services Projects 2022+*, as for Assignments 7-9).
2. **Password:** the repository holds none. To run, set the project and both packages to *EncryptSensitiveWithUserKey*, open `DW.conmgr`, type the password, tick *Save my password*, click *Test Connection*, then *OK* and save all (Ctrl+Shift+S). Visual Studio runs a package from the saved files, so a password that's only typed in fails (login error 0x80040E4D).
3. **Output folder:** open `Project.params` and set `OutputFolder` to the `Assignment 10\results` folder of your copy of the repository.
4. Run `CategoryAverage_python.dtsx` (seconds), then `CategoryAverage_IS.dtsx` (it reads 39.5 million fact rows over the VPN: under 10 minutes on 3 Dec).
5. In SSMS, run `Assignment10_check.sql` and compare C2b with the CSVs.
6. **Before committing:** set the project **and every package** back to *DontSaveSensitive* and save all. That removes the saved password. The project and its packages must always have the same protection level, or the build fails.

## Results

**Run on 3 Dec (both packages), checked with `Assignment10_check.sql`:**
- **Full table:** 14 rows, 25,345,226 likes and 890,277 posts (C1, C2a): every like and every post on the server is in a category, so nothing is left out. Overall, a post gets 28.47 likes on average; 21.16 without the retruths with copied counters (18,713,036 likes on 884,521 posts).
- **The file matches the plain-SQL result row by row** (C2b, every column of both copies), and the spot check with plain counts (C3: COVID, Media, Reactions) gives the same likes, posts and other categories.
- **Sample:** `category_average_python.csv` matches `expected_category_average_python.csv` on every row and column. SSIS writes numbers below 1 without the leading zero (`.4601`), as in Assignments 8 and 9.

### Full table (`_IS`), ordered by the ratio

| Category | Posts | Avg likes | Avg likes, others | **Ratio** | Avg likes without copied | Others without copied | **Ratio without copied** |
|---|---:|---:|---:|---:|---:|---:|---:|
| No text / media only | 4,421 | 253.35 | 27.35 | **9.26** | 19.63 | 21.16 | **0.93** |
| Election and January 6 | 27,763 | 58.65 | 27.50 | **2.13** | 36.95 | 20.65 | **1.79** |
| Media, news links and big tech | 120,428 | 44.08 | 26.03 | **1.69** | 34.51 | 19.07 | **1.81** |
| Justice, FBI and conspiracy theories | 46,215 | 44.30 | 27.60 | **1.60** | 31.92 | 20.57 | **1.55** |
| Economy, energy and border | 21,448 | 38.81 | 28.21 | **1.38** | 30.76 | 20.92 | **1.47** |
| Campaign and candidates | 65,981 | 37.31 | 27.76 | **1.34** | 30.80 | 20.38 | **1.51** |
| Biden, Democrats and the left | 64,068 | 35.94 | 27.89 | **1.29** | 26.37 | 20.75 | **1.27** |
| Foreign affairs and war | 27,394 | 26.84 | 28.52 | **0.94** | 20.16 | 21.19 | **0.95** |
| Faith, family and social issues | 36,323 | 23.44 | 28.68 | **0.82** | 21.49 | 21.14 | **1.02** |
| COVID and health | 16,527 | 21.55 | 28.60 | **0.75** | 19.52 | 21.19 | **0.92** |
| Community and greetings | 51,619 | 19.88 | 29.00 | **0.69** | 16.79 | 21.43 | **0.78** |
| Other (general comment) | 222,444 | 19.91 | 31.32 | **0.64** | 15.86 | 22.93 | **0.69** |
| Culture, sports and entertainment | 38,029 | 15.54 | 29.05 | **0.53** | 14.07 | 21.47 | **0.66** |
| Reactions | 147,617 | 11.21 | 31.90 | **0.35** | 7.68 | 23.84 | **0.32** |

**What it shows:**
- **Political news gets the likes.** Election (2.13), Media (1.69), Justice (1.60), Economy (1.38), Campaign (1.34) and Democrats (1.29) are above 1 in both results. Foreign affairs is close to 1. Faith, COVID, Community, Other, Culture and Reactions are below. Without the copied counters the order of these 13 categories changes only between neighbours (Media passes Election; Campaign passes Economy; Faith passes Foreign affairs, at 1.02). Election keeps the highest average without them (36.95 likes per post against Media's 34.51, as in Assignment 9).
- **No text is just an effect of the copied counters.** Its 9.26 drops to 0.93: a third of its posts (1,438 of 4,421) are retruths with copied counters, and they carry 94.8% of its likes (1,061,535 of 1,120,078; 94.9% of the likes with a known date in Assignment 9). A repost of a popular post with no text of its own carries that post's likes. In the report we give No text with this note, not as the most liked category.
- **Reactions is the least liked category** in both results (0.35 and 0.32): posts of three words or fewer with no topic (Assignment 2) get about a third of the likes of a post elsewhere.
- **The pooled ratio depends a bit on a category's size.** The others are every post except the category's own, so a large category moves its own comparison: Media (13.5% of the posts, above average) is compared with weaker others (26.0) and ranks above Justice, though their averages are nearly equal (44.08 and 44.30). Other (25%, below average) is compared with stronger others (31.3) and ranks below Community, though their averages are nearly equal (19.91 and 19.88). The same is why Media passes Election without the copied counters. The averages are in the table, so the report can mention both.
- **The retruths with copied counters** are 5,756 posts (0.65%) with 6,632,190 likes (26.2% of all likes; the same likes as Assignment 9's C6, so none of them has an unknown date).

### Other readings (C4, full table)
- **Mean of the other averages** (`b_mean_of_others`): every ratio falls (Election 1.29, Media 0.94), because No text's 253 likes per post weigh as much as any other category in the mean. That is the reason for the pooled average (L-14).
- **Known dates only** (`c_known_dates`, as Assignment 9): No text 9.41 instead of 9.26, every other category within 0.08 of the result (Election 2.16, Reactions 0.35); the 425,001 likes with an unknown date change no conclusion.
- **Without the dominant posts only** (`d_no_dominant`, the eight dominant retruth rows on the server): almost the same as the result (Reactions 0.30 instead of 0.35, No text 9.36); the copied counters matter, not the dominant posts alone (L-13).
- **Without repeated likes** (`e_no_repeats`): 13,238,008 of the 25,345,226 likes (52.2%) repeat a (post, user); that is 61.4% of the likes by a known user, the figure of Assignment 3, since a like by the unknown user (3,800,636) is never a repeat. No text falls to 5.71 and Election to 1.74 (70.1% and 60.7% of their likes are repeats); the other ratios move by at most 0.15, and only Campaign and Economy swap places.
- **Likes on posts without a creation on the server** (`f_created_posts`): none (0.0% in every category), so numerator and denominator cover the same posts. On the sample, many likes fall on posts whose creation is not in the sample. That is a property of the sample only.

### How the likes are spread (C5, full table)

| Category | Posts with 0 likes | Median | 90th percentile | Max | Average |
|---|---:|---:|---:|---:|---:|
| No text | 18.3% | 4 | 451 | 13,905 | 253.35 |
| Election | 56.4% | 0 | 21 | 9,379 | 58.65 |
| Justice | 43.1% | 1 | 30 | 8,772 | 44.30 |
| Media | 55.0% | 0 | 72 | 18,995 | 44.08 |
| Economy | 43.3% | 1 | 44 | 7,859 | 38.81 |
| Campaign | 21.8% | 2 | 38 | 10,398 | 37.31 |
| Democrats | 40.9% | 1 | 29 | 9,630 | 35.94 |
| Foreign affairs | 40.5% | 1 | 29 | 11,338 | 26.84 |
| Faith | 30.8% | 1 | 30 | 5,549 | 23.44 |
| COVID | 43.6% | 1 | 27 | 6,529 | 21.55 |
| Other | 38.5% | 1 | 9 | 22,069 | 19.91 |
| Community | 35.5% | 1 | 36 | 9,134 | 19.88 |
| Culture | 35.7% | 1 | 9 | 6,476 | 15.54 |
| Reactions | 48.0% | 1 | 3 | 31,340 | 11.21 |

- **Every average comes from a few posts.** The median post gets 0-4 likes and 18-56% of the posts get none. The averages of 11-253 are pulled up by a small share of very liked posts (in Election, Justice, Democrats, Other, Culture and Reactions even the 90th percentile is below the average). So "a post of Election gets twice the likes" means its popular posts are more popular, not that a typical post is: more than half of Election's posts (56.4%) get no like at all.
- The maximum of Reactions (31,340) is the dominant post's counter (D4a).

### Sample (`_python`)
14 rows; 459,023 likes and 2,418 posts (the same posts as Assignments 8 and 9 on this copy); without the copied counters 195,371 likes and 2,399 posts. The file equals the Python result. The sample isn't a picture of the full table: it holds the events of the 5% subsample, its eight dominant rows hold most of its likes (Reactions 4.79, 0.75 without the copied counters), and many of its likes fall on posts whose creation is not in the sample. Its ratios are just for checking the package.

## Notes for the report
- **What the ratio says:** above 1, a post of the category gets more likes than a post outside it, on average; below 1, fewer. Because the others are pooled, the ratio compares a post of the category with a post anywhere else, and a large category (Other, Media, Reactions) moves the "others" of every other category more than a small one.
- **Why pooled and not the mean of the other averages:** the plain mean gives a category of 4,421 posts the same weight as one of 222,444. C4 (`b_mean_of_others`) shows that reading.
- **Copied counters:** the report gives both results in one table, as Assignment 9. A retruth with copied counters carries the likes of a post that is otherwise missing, so it raises its category's average without being a popular post of that category (L-13).
- **Every date:** the 425,001 likes with an unknown date are all of 2024 (L-01); leaving them out moves No text from 9.26 to 9.41 and every other ratio by less than 0.08 (C4 `c_known_dates`).
- **Averages hide the spread:** the median post gets 0-4 likes in every category (C5), so the ratio compares the popular posts of the categories. The report says so in one line.

## Final check

We ran the check scripts again on the final database, and every figure above came out the same: 14 rows on 25,345,226 likes and 890,277 posts; the ratios with and without the copied counters (Election 2.13 / 1.79 ... Reactions 0.35 / 0.32); C3-C5.
