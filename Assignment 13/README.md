# Assignment 13: Is engagement concentrated in a few posts? (SSIS)

**The project text:** define another interesting query from the previous results and the data understanding phase, answer it in SSIS, and explain why it's interesting.

**Our query** (Leslie's question; `DECISIONS.md` Q13, `DECISION_LOG.md` L-19): is engagement concentrated in a small share of the posts, or spread evenly over them? The query covers every post on the server and four measures: likes, retruths, replies, and their sum (engagement). For each measure it gives the share held by the top 1, 5, 10, 25, 50 and 100% of the posts.

**In short:** yes. The top 1% of the 890,277 posts hold 58.6% of the engagement and the top 5% hold 86.4%, while 41.6% have none. The concentration holds without the retruths with copied counters (51.2% and 83.3%) and without repeats (44.4% and 78.3%).

## Why it's interesting
- **It follows from the earlier results:**
  - In Assignment 10 the median post of every category gets 0-4 likes while the averages run to 11-253 (F16).
  - Assignment 11 found flopping rare because so many posts sit near zero.
  - Assignment 12 found the likes on the big accounts concentrated in a few users.

  This query measures that same skew over the posts themselves, for all three kinds of engagement.
- **It tells us how to read every average in the report.** If a small share of the posts holds most of the engagement, likes per post describe those few posts, not the typical one. So the medians go beside the averages.
- **It separates real concentration from quirks of the data.** The share without the retruths with copied counters shows how much comes from posts that carry another post's counters (L-13). The share without repeats shows how much comes from the same users engaging again (D4b). The 2022 and 2024 scrapes show whether the two collections behave alike (F15).

## How we read it
(`DECISIONS.md` Q13, `DECISION_LOG.md` L-19)
- **Posts:** every post with its counted creation on the server, `post_created = 1` (890,277; retruths included, L2). A post with no engagement counts as 0.
- **Likes, retruths and replies** are the post's `LI`, `RET` and `REP` events in `FACT_EVENTS_IS`, every date, repeats counted (D3, D4b). **Engagement** is their sum.
- **Top x%:** the ceiling(posts × x / 100) posts with the highest value of that measure. Each measure is ranked on its own, so the likes column is the share of the likes held by the most-liked posts. Posts tied at the cut don't change the sum.
- **Five readings:**

  | Reading | What it keeps |
  |---|---|
  | `all` | every post |
  | `without_copied` | leaves out the retruths with copied counters (L-13) |
  | `without_repeats` | counts only events with `is_repeat = 0` (D4b) |
  | `scrape_2022` | only the posts of the 2022 scrape |
  | `scrape_2024` | only the posts of the 2024 scrape |

- **Shares** are in %, rounded to 4 decimals; `zero_pct` is the share of the posts with none of the measure.
- **We only use the server's events** (clarification sheet): the result is on `FACT_EVENTS_IS`, and the `_python` file is the same package run on the sample, for checking.

**Why not `DIM_POST`'s counters (the first version):**
- The first version ranked the posts by `like_count + retruth_count + reply_count` on `DIM_POST_IS`. Those counters include the 35,181 ARFF posts, which have no server events and whose counters aren't compressed: their median engagement is 14,458, against 1 for the truths posts.
- They are 3.8% of the posts but hold 94.2% of the counters' engagement, and 29,621 of the 46,480 posts in that version's top 5%. So its "top 5% = 98.4%" mostly measured the gap between the two sources.
- Assignments 7-21 use only the server's events (clarification sheet), likes are `LI` events (D3), and counters of different sources are never mixed (W3). `Assignment13_check.sql` C3 reproduces that first reading and its ARFF share for the report.

## Files

| File | What it is |
|---|---|
| `Assignment13_SSIS/` | the SSIS project: `Concentration_IS.dtsx` (full table), `Concentration_python.dtsx` (sample), the shared connection `DW.conmgr`, the project parameter `OutputFolder` |
| `results/concentration_IS.csv` | 120 rows: 5 readings × 4 measures × 6 thresholds |
| `results/concentration_python.csv` | the same on the sample |
| `results/expected_concentration_python.csv` | the sample's file, computed in Python from `dw_csv` before the run (sort and cut), to compare with the package's |
| `Assignment13_check.sql` | read-only: coverage (C1), the file recomputed with `ROW_NUMBER` (C2), the first version's reading on the counters and its ARFF share (C3), the 20 posts with the most engagement (C4) |

**Columns:**
- `reading, measure`: as above.
- `posts`, `total`: the reading's posts and the measure summed over them.
- `posts_with_zero, zero_pct`: the posts with none of the measure.
- `top_pct_of_posts` (1, 5, 10, 25, 50, 100) and `top_posts` (that many posts).
- `top_sum, top_share_pct`: what those posts hold.

SSIS writes numbers below 1 without the leading zero (`.5508`), as in Assignments 8-12.

## The data flow (both packages, data flow "Concentration")

```
OLE DB Source (4 fact columns) → Lookup Event type → Derived Column "Counters" → Aggregate "Per post"
→ Conditional Split "Posts" (counted creation) → Lookup Post (copied counters, scrape year)
→ Multicast "Readings" → 5 × (Conditional Split where needed → Derived Column: reading, likes, retruths, replies) → Union All
→ Derived Column "Engagement" → Multicast "Measures" → 4 × Derived Column (measure, value) → Union All
→ Aggregate "Histogram" (posts per value) → Multicast
   ├─ 2 × Sort → Merge Join "Pairs" (self-join) → Derived Column → Aggregate "Rank" (posts above each value) → Sort ─┐
   └─ Aggregate "Totals" → Multicast → 6 × Derived Column (threshold K) → Union All → Sort ───────────────────────────┤
Merge Join "Thresholds by value" ◄─────────────────────────────────────────────────────────────────────────────────┘
→ Derived Column "Top part" → Aggregate "Top sums" → Derived Column "Shares" → Sort → concentration.csv
```

1. **Per post.** The source reads four fact columns, with no filter and no logic. *Counters* marks likes, retruths and replies, also without repeats, and the counted creation. *Per post* sums them per post, and *Posts* keeps the posts with their creation.
2. **Readings and measures as rows.** Each reading is a branch of a Multicast, filtered where needed and labelled by a Derived Column. A Union All stacks them. The four measures are stacked the same way, so one set of components handles all 20 combinations.
3. **The top K without a window function** (as Assignment 12, LDS guide 9.3):
   - *Histogram* counts the posts per value: n posts with value v.
   - A Merge Join pairs every value with every other value of the same reading and measure, and *Rank* sums the posts above each value.
   - *Thresholds* gives K = (posts × x + 99) / 100 in whole numbers, which is the ceiling of posts × x / 100.
   - The top K holds min(n, K - above) posts at value v, so `top_sum` = Σ min(n, K - above) × v. The histogram is small (at most a few thousand values per measure), so the self-join stays manageable on the full table.
4. **Shares:** `top_sum` / `total` and the share of posts with zero, with the reading and measure names.

The only SQL is the column lists of the source and the Lookups. We dropped the earlier version's C# Script Component and its result table in the warehouse database: the result is a CSV, as in Assignments 8-12.

## Running it
1. Pull, close Visual Studio, then open `Assignment13_SSIS/Assignment13_SSIS.slnx`.
2. **Password:** the repository holds none. To run, set the project **and both packages** to *EncryptSensitiveWithUserKey*. Then:
   1. Open `DW.conmgr`, type the password and tick *Save my password*.
   2. Click *Test Connection*, then *OK*.
   3. Save all (Ctrl+Shift+S). Make sure the project itself is saved too, not only the packages.
3. **Output folder:** open `Project.params`. `OutputFolder` is `C:\Users\hajar\GitHub\LDS-repo\Assignment 13\results`. Change it if your copy of the repository is elsewhere.
4. Run `Concentration_python.dtsx` (seconds), then `Concentration_IS.dtsx`. It reads 39.5 million fact rows over the VPN, about as long as Assignments 8-12. The self-join then pairs tens of millions of value rows in memory, which adds a few minutes. If the OLE DB Source fails in `PrimeOutput` (0xC0202009), the VPN dropped, so just run it again.
5. In SSMS, run `Assignment13_check.sql` in one window. Compare C2a with the column sums of `concentration_<copy>.csv` and C2b with its rows. Save C3 and C4 for the report.
6. **Before committing:** set the project **and every package** back to *DontSaveSensitive* and save all.

## Results

### Sample (`_python`)
120 rows, 2,418 posts. Before the run, the Python result, a step-by-step emulation of the package's histogram method and `Assignment13_check.sql` (run in SQLite) agreed on every row. **After the run (5 Dec)**, `concentration_python.csv` matches `expected_concentration_python.csv` on all 120 rows. 94.5% of the sample's posts have no like, so its shares are near 100% and are only useful for checking the package. C1 counts 62,035 sample posts with events but no counted creation: the ARFF posts, whose events are only in the sample (D6). Their events are why C1 has 459,023 likes against the file's 282,071.

### Full table (`_IS`), run 5 Dec
**Checks:**
- `concentration_IS.csv` matches the plain-SQL recomputation with `ROW_NUMBER` (C2b) on all 120 rows and every column.
- Its sums match C2a: 1,326,182,596 for `top_sum` and 27,162,932 for `top_posts`.
- C1: 890,277 posts; their 25,345,226 likes, 9,763,673 retruths and 3,313,991 replies are every `LI`, `RET` and `REP` event on the server. One post has events but no counted creation. It has no like, retruth or reply, so no engagement is left out.
- C3 reproduces the first version exactly (counters, all sources): 52.70% and 98.35%, the ARFF posts with 94.23% of that engagement and 29,621 of its top-5% posts.

**Engagement (likes + retruths + replies), share held by the top x% of the posts:**

| Reading | Posts | No engagement | Top 1% | Top 5% | Top 10% | Top 25% | Top 50% |
|---|---|---|---|---|---|---|---|
| `all` | 890,277 | 41.6% | 58.56% | 86.38% | 94.30% | 98.53% | 99.81% |
| `without_copied` | 884,521 | 41.9% | 51.17% | 83.31% | 92.80% | 98.07% | 99.75% |
| `without_repeats` | 890,277 | 41.6% | 44.41% | 78.30% | 89.95% | 97.19% | 99.62% |
| `scrape_2022` | 756,489 | 48.9% | 61.21% | 90.17% | 97.07% | 99.22% | 99.98% |
| `scrape_2024` | 133,788 | 0.0% | 31.70% | 54.93% | 67.79% | 84.59% | 94.49% |

**Each measure, reading `all`:**

| Measure | Total | Posts with none | Top 1% | Top 5% | Top 10% | Top 25% |
|---|---|---|---|---|---|---|
| Likes | 25,345,226 | 41.6% | 59.81% | 87.11% | 94.55% | 98.47% |
| Retruths | 9,763,673 | 76.3% | 59.77% | 88.26% | 96.46% | 100.00% |
| Replies | 3,313,991 | 62.7% | 53.12% | 80.78% | 89.74% | 96.70% |
| Engagement | 38,422,890 | 41.6% | 58.56% | 86.38% | 94.30% | 98.53% |

**What the results say:**
1. **Engagement is strongly concentrated.**
   - The top 1% of the posts (8,903) hold 58.6% of all engagement, the top 5% hold 86.4% and the top 10% hold 94.3%.
   - At the other end, 370,215 posts (41.6%) have no like, retruth or reply at all.
   - Likes and retruths are concentrated alike (59.8% in the top 1%). Replies are the least concentrated (53.1%, and 80.8% in the top 5%).
   - Retruths are the rarest: 76% of the posts have none, so the top 25% already hold all of them.
2. **Why so many posts have nothing.**
   - Every post without engagement is from the 2022 scrape: 48.9% of its posts, against none of the 2024 scrape.
   - By the counters, which the events follow on about 95% of the posts (D3): 240,307 of the 372,931 2022 posts with zero counters (64%) are retruths. The 372,931 isn't the same as the 370,215 above: it counts posts whose counters are all zero, while the 370,215 counts posts with no like, retruth or reply event. A retruth isn't liked itself (F17), so most of these zeros are retruths rather than ignored posts.
   - Every 2024 post has at least one like and one reply. That collection seems to hold only posts that already had reactions, so it has no zeros (F15).
3. **The very top is copied counters.**
   - C4, the 20 posts with the most engagement:
     - 18 are retruths with copied counters: the eight dominant rows (50,660 each), then retruths that copy the counters of other posts (27,602-32,513).
     - Only two are original posts, both Trump's (32,401 and 27,670).
   - Without the retruths with copied counters (0.65% of the posts), the top 1% hold 51.2% instead of 58.6%, and the top 5% hold 83.3% instead of 86.4%. The concentration stays strong.
4. **Repeats add to it.**
   - Counting each user once per post and event type, the top 1% hold 44.4% and the top 5% hold 78.3%.
   - Leaving the repeats out lowers every top share, so the repeated events fall disproportionately on the posts that already have the most engagement. This matches Assignment 12, where a small pool of heavy users gives most of the likes.
5. **The two scrapes differ.**
   - 2022: 61.2% in the top 1%, 90.2% in the top 5%.
   - 2024: 31.7% and 54.9%.
   - Part of the gap comes from the 2024 collection having no post without reactions: its shares are over posts that were all engaged with. The rest comes from the different scale of the two scrapes (F15).
6. **Against the first version (counters, `DIM_POST_IS`):**
   - The counters gave 52.70% for the top 1% and 98.35% for the top 5%. The events give 58.56% and 86.38%.
   - The difference is the ARFF posts: 3.8% of the counters' posts, holding 94.2% of their engagement (C3), and absent from the server's events.

**Answer:** yes. On the server's events, engagement is concentrated in a small share of the posts in every reading. The top 10% hold 89.9-97.1% of it in every reading except the 2024 scrape, where they hold 67.8%. The size of the share depends on what we count: copied counters and repeats raise it, and the 2024 collection, which has no post without reactions, lowers it. So in the report we give the main figure with these readings beside it.

## Notes for the report
- **Credit:** the question, the six thresholds, the split into likes, retruths and replies, and the check without copied counters are Leslie's (first version, 5 Dec). The rebuild keeps them and changes the source (events, not counters), the method (native components, no Script Component) and the output (a CSV, no table in the warehouse).
- **The events follow the compressed counters of 2022** (F1, F2: floor(original ^ 0.8)). The compression shrinks the largest values most, so the real concentration on the platform was stronger than the 2022 figures show. The 2024 posts come from another scrape (F15), which is why they are shown apart.

## Final check

We ran the check scripts again on the final database, and every figure above came out the same: engagement shares of every reading (top 1% 58.56%, top 5% 86.38%, 41.6% of posts with none); the dominant and copied rows at the top.
