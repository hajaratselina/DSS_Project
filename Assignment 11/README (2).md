# Assignment 11 · Trending and flopping posts per user and category (SSIS)

**The question:** for each user and category, (1) the trending percentage: the share of posts whose likes exceed the user's average by at least one standard deviation; (2) the trending factor: trending posts minus flopping posts (likes below the user's average by at least one standard deviation), normalised so that −1 means only flopping and 1 only trending. Edge cases must be documented. The same statistics are saved in a separate file for the posts that repost Donald Trump.

**How we read it** (`DECISIONS.md` Q11, D3, D4a, D4b, L2):
- **A post** is a creation event that is not a repeat: the `post_created` flag of the fact table. Each post counts once, retruths included.
- **The likes of a post** are its `LI` events (D3), repeats included (D4b). A post nobody liked counts with 0 likes.
- **The user is the author** (`author_user_key`); the unknown author (−1) is left out.
- **Mean and standard deviation are over all the user's posts**, whatever the category ("the user's average"). The standard deviation is the population one (divide by n).
- **Trending:** likes ≥ mean + 1 sd. **Flopping:** likes ≤ mean − 1 sd.
- **Per user and category:** trending percentage = trending / posts × 100; trending factor = (trending − flopping) / (trending + flopping).
- **Trump file:** the user's posts with `reposts_trump = 1`, judged against the same mean and sd.
- The answer is on `FACT_EVENTS_IS`; the same package on `FACT_EVENTS_python` (the sample) gives a smaller result to check by hand.

**Edge cases** (counted in `Assignment11_check.sql` N3):
- **sd = 0** (one post, or all posts with the same likes): no trending or flopping post is possible; percentage 0, factor 0. 10,193 of 18,672 authors: 8,860 with one post, 1,333 with several posts all liked equally (often all 0).
- **No trending and no flopping post** in a group: factor 0 instead of a division by zero (33,966 of 54,061 rows).
- **Flopping impossible:** likes are skewed, so for 3,136 authors the sd is larger than the mean and mean − 1 sd is below 0 likes. Trending posts therefore outnumber flopping ones (57,990 against 9,257) and factors lean towards +1.
- **Dominant posts (D4a):** the 8 dominant posts have `reposts_trump = 0` (N5), so they are not in the Trump file; in the all-posts file they count as ordinary posts of their 8 authors.

## Files

| File | What it is |
|---|---|
| `Assignment11_SSIS/` | the SSIS project: `Trending_IS.dtsx` (full table), `Trending_python.dtsx` (sample), the connection `DW.conmgr`, the project parameter `OutputFolder` |
| `results/trending_IS.csv` | one row per user and category |
| `results/trending_trump_IS.csv` | the same, only the posts that repost Trump |
| `results/trending_python.csv`, `results/trending_trump_python.csv` | the same on the sample |
| `Assignment11_check.sql` | recomputes the results with plain SQL (`AVG`, `STDEVP`): totals (N1), posts (N2), edge cases (N3), reposts of Trump (N4), dominant posts (N5) |
| `Assignment11_spot_check.sql` | five users recomputed one by one (most posts, Trump, sd = 0 with several posts, most flopping posts, most reposts of Trump), to compare with their rows in the CSVs |

## The data flow (data flow "Trending", both packages)

```
OLE DB Source → Lookup Event type → Counters → Keep → Aggregate "Per post" → Real posts → Lookup Posts
→ Squares → Multicast → [Aggregate "Per author" → Mean and sd → Sort] + [Sort] → Merge Join → Trending flopping
→ Multicast "Two files" → Aggregate "Per author and category" → Statistics → Lookup User → Lookup Category → Results
                        → Trump reposts → the same four steps → Results Trump
```

- **OLE DB Source:** `post_key, author_user_key, category_key, event_type_key, post_created` from the fact table, the only SQL in the flow.
- **Lookups** (full cache, `DW`): event type code; `reposts_trump` and `dominant_post` from `DIM_POST`; `username`, `follower_count`; `category_name`.
- **Counters / Keep:** `created` and `like` as 0/1; only creations and likes go on.
- **Per post** (Aggregate): likes per post. **Real posts:** `created > 0 && author_user_key != -1`, so each post counts once, 0 likes included.
- **Per author + Mean and sd:** `mean = sum_likes / n`, `sd = SQRT(ABS(sum_sq / n − mean²))` in `DT_R8`.
- **Sort + Merge Join** on the author: each post gets its author's `n_posts`, `mean`, `sd`.
- **Trending flopping:** `trending = (sd > 0 && likes >= mean + sd)`, `flopping = (sd > 0 && likes <= mean - sd)`.
- **Per author and category + Statistics:** `trending_pct` and `trending_factor`, rounded to 4 decimals (`DT_NUMERIC(18,4)`).
- **Results / Results Trump:** `@[$Project::OutputFolder] + "\\trending_IS.csv"` and `"\\trending_trump_IS.csv"` (`_python` in the sample package).

**Output columns:** `author_user_key, category_key, author_posts, author_mean, author_sd, posts, trending, flopping, trending_pct, trending_factor, username, follower_count, category_name`. `author_mean` and `author_sd` are written at full precision, because the flags are decided on them.

## Running it
1. Open `Assignment11_SSIS/Assignment11_SSIS.slnx` in Visual Studio (SQL Server Integration Services Projects 2022+).
2. The repository holds no password (*DontSaveSensitive*). To run: set the project and both packages to *EncryptSensitiveWithUserKey*, type the password in `DW.conmgr`, save all. Before committing, set them back to *DontSaveSensitive*.
3. Set `OutputFolder` in `Project.params` to the `Assignment 11\results` folder of your copy.
4. Run `Trending_python.dtsx`, then `Trending_IS.dtsx` (reads the 39.5 million fact rows).
5. Run `Assignment11_check.sql` and `Assignment11_spot_check.sql` in SSMS and compare them with the CSVs.

## Results

Both packages give exactly the totals of the independent SQL check:

| | rows | posts | trending | flopping |
|---|---|---|---|---|
| all posts, `_IS` | 54,061 | 890,277 | 57,990 | 9,257 |
| Trump file, `_IS` | 6,503 | 32,813 | 1 | 260 |
| all posts, `_python` | 1,774 | 2,418 | 37 | 18 |
| Trump file, `_python` | 69 | 72 | 0 | 0 |

- The 890,277 posts are the posts created in `FACT_EVENTS_IS`, as in Assignments 7 and 8.
- In the sample, 1,087 of 1,127 authors have sd = 0: with so few posts per author, the statistic needs the full table.
- **Reposts of Trump are almost never liked:** 32,812 of 32,813 have 0 likes (mean 0.13), against 39% of the other posts (mean 29.6). The likes go to Trump's original, so the users' reposts of Trump sit below their own normal: 1 trending against 260 flopping, and 150 user–category rows with factor −1.
