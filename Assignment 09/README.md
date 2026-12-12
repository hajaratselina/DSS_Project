# Assignment 9: Cumulative likes per post, per category and month (SSIS)

**The question:** for each post category (Assignment 2) and each month, the ratio between the cumulative number of likes of the category and the total number of posts, including reposted ones.

**In short:** 462 rows (14 categories × 33 months), the same as the SQL check. In October 2024, No text has 252.92 cumulative likes per post, Election 58.26 ... Reactions 11.09. Without the retruths with copied counters, Election comes first (36.55) and No text drops to 18.98.

**How we read it** (`DECISIONS.md` Q9, `DECISION_LOG.md` L-12):
- **Likes** are the `LI` events on the category's posts (`FACT_EVENTS.category_key`, the post's category on every event). We count repeated likes as they are (D3, D4b).
- **Posts** are the category's posts created: `post_created = 1`, a `CR` event that is not a repeat (L2). **Retruths are posts too, so reposted content is included.** The `RET` events aren't posts: they're reactions to a post, generated from its retruth counter (D4b), so we don't count them. `Assignment9_check.sql` C5 shows the ratio if we did.
- **Cumulative** means from the first month up to month m, for both the likes and the posts. The ratio is likes so far / posts so far, i.e. the category's average likes per post up to that month. We read "the total number of posts" as the category's posts up to m, so both sides cover the same months. C5 gives the other readings for the report.
- **Months are the months of the events**, a like by the month it was made and a post by the month it was created, on the US Eastern calendar (L-07). We leave out likes with an unknown date (the placeholder dates, L-01), and C1 counts them. Every post created has a known date.
- **Which months:** every month in which some category has a like or a post. A category's rows start in its first month with a like or a post. A later month with no activity still gets a row: the cumulative figures carry over, with 0 likes and 0 posts in that month.
- **No division by zero:** if a category has likes but no post yet, its ratio is empty (only possible in the sample).
- **We keep the retruths with copied counters** (D4a, L-13). A retruth isn't liked itself: the likes on it are its original's, copied over, and the server generated like events from them. 5,756 such retruths (0.65% of the posts, the dominant posts among them) hold 26.6% of the likes with a known date. The main result counts every event, like every other result does; `Assignment9_check.sql` C6 gives the comparison without them.
- **We only use the server's events** (clarification sheet). The main result is on `FACT_EVENTS_IS`. The same package on `FACT_EVENTS_python` (the sample, which also has ARFF events up to 2026) gives a small result we can check by hand.

## Files

| File | What it is |
|---|---|
| `Assignment9_SSIS/` | the SSIS project: `CumulativeLikes_IS.dtsx` (full table), `CumulativeLikes_python.dtsx` (sample), the shared connection `DW.conmgr`, the project parameter `OutputFolder` (`Project.params`) |
| `results/cumulative_likes_IS.csv` | the result on the full table: one row per category and month (462 rows) |
| `results/cumulative_likes_python.csv` | the same on the sample |
| `results/expected_cumulative_likes_python.csv` | the sample's result computed in Python from `dw_csv` (the files Assignment 5 loaded), to compare with the package's file |
| `Assignment9_check.sql` | read-only: coverage (C1), the whole result again with window functions (C2), a spot check on `date_key` only (C3), figures for the report (C4, C5), the comparison without the retruths with copied counters (C6) |

**Output columns:** `category_key, category_code, category_name, month_key` (YYYYMM), `likes_month, posts_month` (in the month itself), `cum_likes, cum_posts` (from the first month up to this one), `ratio` = cum_likes / cum_posts, 4 decimals.

## The data flow (both packages, data flow "Cumulative likes")

```
OLE DB Source (5 fact columns) → Lookup Event type → Derived Column "Counters" → Conditional Split "Keep"
→ Lookup Month → Aggregate "Per category and month" → Multicast "Copies"
   ├─ Aggregate "Months" → Derived Column "Join key months" → Sort "Sort months" ─┐
   └─ Derived Column "Join key rows" → Sort "Sort rows" ──────────────────────────┴→ Merge Join "Every month up to this one"
→ Conditional Split "Up to this month" → Derived Column "This month" → Aggregate "Cumulative"
→ Derived Column "Ratio" → Lookup Category → Sort "Order" → Flat File "Results"
```

1. **Source:** `category_key, date_key, event_type_key, post_created, date_usable` from the fact table. That's the only SQL in the flow, with no filter and no logic.
2. **Counters** (after the event-type Lookup): `likes = event_type_code == "LI" ? 1 : 0` and `posts = post_created ? 1 : 0`.
3. **Keep:** `(likes + posts) > 0 && date_usable`, so retruth and reply events and the unknown dates drop out.
4. **Month:** a Lookup on `DIM_DATE` gives `month_key` (YYYYMM). The **Aggregate** groups by `category_key, month_key` and sums `likes_month` and `posts_month`: at most a few hundred rows.
5. **Running total without analytic SQL** (DSS I lesson 16: the self-join running total). SSIS has no window function and no cross join, so:
   - the **Multicast** makes two copies of the monthly rows;
   - one copy becomes the list of months (**Aggregate** on `month_key`);
   - both get the constant `join_key = 1` (**Derived Column**) and are **Sorted** on it, because Merge Join needs sorted inputs (lab lessons 10-11);
   - the **Merge Join** (inner) on the constant key pairs every month m with every monthly row (category, month m′), so it acts as a cross join (the lab's customer × month grid, exercise 9.4). The right side's month becomes `from_month_key`;
   - **Up to this month** keeps `from_month_key <= month_key`;
   - **Cumulative** (Aggregate) groups by `category_key, month_key`: the sums of `likes_month` and `posts_month` are the cumulative figures. **This month** (Derived Column) first copies the row of month m itself, so the month's own figures can be summed beside them.
6. **Ratio** (Derived Column): `cum_posts == 0 ? NULL : ROUND(cum_likes / cum_posts, 4)` as `DT_NUMERIC(18,4)`, the same rounding as Assignment 8 (L-11).
7. **Category** (Lookup) adds the code and the name. **Order** (Sort) orders by category and month. **Results** writes a UTF-8 CSV with a header and the `"` qualifier. The path is `@[$Project::OutputFolder] + "\\cumulative_likes_IS.csv"` (or `_python`).

The heavy part is steps 1-4 on 39.5 million rows. The Sorts and the Merge Join only see the monthly rows (14 categories × about 33 months on the full table, so about 15,000 pairs), so the blocking components cost nothing here. We bring in the dimensions with Lookups (not Merge Joins), as in Assignment 8, because they fit in memory.

## Running it
1. Open `Assignment9_SSIS/Assignment9_SSIS.slnx` in Visual Studio (*SQL Server Integration Services Projects 2022+*, as for Assignments 7 and 8).
2. **Password:** the repository holds none. To run, set the project and both packages to *EncryptSensitiveWithUserKey*, open `DW.conmgr`, type the password, tick *Save my password*, click *Test Connection*, then *OK* and save all (Ctrl+Shift+S). Visual Studio runs a package from the saved files, so a password that's only typed in fails (login error 0x80040E4D).
3. **Output folder:** open `Project.params` and set `OutputFolder` to the `Assignment 09\results` folder of your copy of the repository.
4. Run `CumulativeLikes_python.dtsx` (seconds), then `CumulativeLikes_IS.dtsx` (it reads 39.5 million fact rows over the VPN: 10-30 minutes, as Assignment 8).
5. In SSMS, run `Assignment9_check.sql` in one window, and compare it with the CSVs.
6. **Before committing:** set the project **and every package** back to *DontSaveSensitive* and save all. That removes the saved password. The project and its packages must always have the same protection level, or the build fails.

## Results

Run on 3 Dec. Both files match the plain-SQL result of `Assignment9_check.sql` (C2b) row by row: 462 rows on the full table, 783 on the sample. SSIS writes ratios below 1 without the leading zero (`.9518`), which reads as the same number.

### Full table (`_IS`)
- **462 rows:** 14 categories × 33 months (February 2022 to October 2024). Every category starts in February 2022, so there are no rows without a ratio and no months without activity.
- **Coverage (C1, C2a):** 24,920,225 likes with a known date (425,001 with an unknown date left out, of 25,345,226) and all 890,277 posts, the same posts as Assignment 7. The cumulative figures of October 2024 add up to exactly these totals.
- **Spot check (C3):** the cumulative likes and posts of COVID, Election and Reactions in July 2022, December 2023 and July 2024, counted on `date_key` alone, equal the CSV.
- **The ratio in October 2024** (C4a, C6): likes per post so far, with every event and without the retruths with copied counters:

| Category | Likes | Posts | Ratio | Likes on copied counters | Ratio without them |
|---|---|---|---|---|---|
| No text / media only | 1,118,145 | 4,421 | 252.92 | 94.9% | 18.98 |
| Election and January 6 | 1,617,458 | 27,763 | 58.26 | 37.8% | 36.55 |
| Media, news links and big tech | 5,291,250 | 120,428 | 43.94 | 22.4% | 34.36 |
| Justice, FBI and conspiracy theories | 2,024,031 | 46,215 | 43.80 | 28.7% | 31.41 |
| Economy, energy and border | 827,161 | 21,448 | 38.57 | 21.4% | 30.51 |
| Biden, Democrats and the left | 2,274,346 | 64,068 | 35.50 | 27.4% | 25.92 |
| Campaign and candidates | 2,291,893 | 65,981 | 34.74 | 19.1% | 28.22 |
| Foreign affairs and war | 724,458 | 27,394 | 26.45 | 25.7% | 19.76 |
| Faith, family and social issues | 818,333 | 36,323 | 22.53 | 8.9% | 20.58 |
| COVID and health | 353,343 | 16,527 | 21.38 | 10.0% | 19.35 |
| Other (general comment) | 4,416,149 | 222,444 | 19.85 | 20.7% | 15.80 |
| Community and greetings | 940,080 | 51,619 | 18.21 | 17.4% | 15.11 |
| Culture, sports and entertainment | 587,224 | 38,029 | 15.44 | 9.6% | 13.98 |
| Reactions | 1,636,354 | 147,617 | 11.09 | 32.1% | 7.56 |

- **No text is only first because of copied counters.** Two thirds of its 2022 posts are retruths; 1,438 of them carry copied counters, none of those has its original in the data, and 94.9% of the category's likes sit on them. Without them its ratio is 19.0, tenth of the 14. Without copied counters the order otherwise changes only between neighbours (Campaign passes Democrats, Faith passes Foreign affairs): political categories lead (Election 36.6, Media 34.4, Justice 31.4, Economy 30.5) and Reactions is last (7.6). That holds with or without them.
- **Over time:** 12 of the 14 ratios peak in November or December 2022 (Reactions has been flat since March 2023; Community peaks in August 2024). They climb through 2022, as the posts of spring and summer 2022 keep collecting likes, stay almost flat through 2023, when there are few events, and fall in 2024, when the months bring about 9 to 26 likes per new post, against 11 to 380 in the months of 2022. *Campaign and candidates* falls most in relative terms (63.6 at the end of 2022, 34.7 in October 2024, -45%), because 37,409 of its 65,981 posts are from 2024. *Community and greetings* is the only one that rises (15.5 -> 18.2): its months of 2024 bring 25.8 likes per new post.
- **The fall in 2024 comes from how the data was collected** (see the notes below).
- **Dominant posts (C4b):** 250,720 of the Reactions likes (15.3%) are on the eight dominant retruth rows, a part of the copied counters. Without them alone Reactions would be about 9.4; without all copied counters it is 7.6.

### Sample (`_python`)
The package's file equals `results/expected_cumulative_likes_python.csv`, computed in Python from `dw_csv` before the run, and the SQL of C2b: 783 rows, 14 categories, 56 months (February 2022 to September 2026, since the sample has ARFF events up to 2026); 457,984 likes with a known date (1,039 left out) and 2,418 posts, the same 881 + 1,537 posts as Assignment 8 on this copy; 5 rows without a ratio (likes before the category's first post) and 6 months without activity inside a category's range.

## Notes for the report
- **What the ratio measures:** the average number of likes per post of the category, from the start of the data up to each month. It rises when a month's posts get more likes than the category's average so far. Likes keep arriving on old posts, so the ratio can rise in a month with no new posts.
- **Coverage, and why 2024 is lower:** 2023 is a trickle (DECISIONS Q17), so the curves are nearly flat through 2023 and move again from June 2024 (88% of that year's events fall in June-August). The 2024 posts get fewer likes each, but three things about the data explain it, so the report shouldn't read it as a drop in engagement:
  - the like counters of 2022 are compressed (`floor(original ^ 0.8)`, Assignment 1), and those of 2024 come from a different scrape of hashtag pages, whose counters looked unreliable (Assignment 1, `truths.csv` 1.19): the events follow these counters, so the two years are on different scales;
  - all 425,001 likes with an unknown date are likes of 2024 (L-01). The 2024 months keep 1,865,579 likes, so about one like in five of 2024 is missing from the monthly figures;
  - the copied counters inflate only the posts of 2022: all 5,756 retruths with copied counters on the server are from the 2022 scrape.
- **Retruths with copied counters** (D4a, L-13): the report gives the main result on every event and the comparison without them (C6) in one table, as above. They are the same posts in Assignments 10 and 11, which report the same comparison. The likes aren't made up and are rarely counted twice: only 75 of the 5,963 retruths with copied counters have their original in the data. A retruth has its original's text, so its likes land in the original's category. What they distort is the likes per post: one repost carries the whole popularity of a post that is otherwise missing.
- **The other readings of "total number of posts"** (C5, October 2024): all of the category's posts at once (the same as Q9 in the last month); the posts of every category (890,277), which only rescales the likes (Media 5.94, COVID 0.40); or the category's posts plus their `RET` events, which puts every category between 1.9 and 2.8, because the generated `RET` events follow the retruth counters and outnumber the posts. Only the Q9 reading tells the categories apart as "likes per post", so the CSV keeps it.
- **SSIS design:** the running total via Merge Join on a constant key is the SSIS version of the self-join running total. C2 does the same with `SUM(...) OVER (PARTITION BY category ORDER BY month ROWS UNBOUNDED PRECEDING)`.

## Final check

We ran the check scripts again on the final database, and every figure above came out the same: 462 result rows over 33 months; the ratios of October 2024 (No text 252.92 ... Reactions 11.09), with and without the copied counters (C6); the dominant posts' 15.3% of the Reactions likes.
