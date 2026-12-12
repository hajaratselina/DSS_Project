# Assignment 11: Trending and flopping posts per user and category (SSIS)

**The question:** for each user and category, (1) the *trending percentage*, the share of the user's posts whose likes exceed the user's average by at least one standard deviation; (2) the *trending factor*, (#trending - #flopping) normalised so that -1 means only flopping and 1 only trending, where a flopping post has likes below the user's average by at least one standard deviation. Document the edge cases. Save the same statistics in a separate file, only for the posts that reposted content from Donald Trump.

**In short:** 6.5% of the 890,277 posts are trending for their author and 1.0% flopping. Campaign posts trend most (10.8%), Reactions least (3.8%). Among the reposts of Trump, 45 trend (44 of them quotes) and 260 flop (all retruths). Every file matches the SQL check.

**History:** Diandra built and ran the first version on 3 Dec. On 4 Dec we checked its logic against our own Python computation on the sample, and it was exact on every row. Then we rebuilt the project on the same design, to add what Q11 and L-13 ask for and to make the Trump file meaningful (L-15):
- the reposts of Trump also include the posts that **quote** one of his posts;
- the same two files **without the retruths with copied counters** (L-13);
- the mean and sd rounded to 4 decimals, as L-11 did for Assignment 8;
- the files sorted by user and category;
- the empty default package and the hard-coded output folder removed;
- the folder `results/` in lower case, like every other assignment.

## How we read it
(`DECISIONS.md` Q11, `DECISION_LOG.md` L-15)
- **A user is the author of the posts.** A post is `post_created = 1`: one per post, retruths included (L2), the same 890,277 posts as Assignments 7-10. Its likes are its `LI` events, every date, repeats counted (D3, D4b), and a post with no likes counts as 0.
- **The user's normal:** the mean and the **population** standard deviation of likes per post over *all* the user's posts, whatever the category. We measure a post against its author, as the question says ("the user's average").
- **Trending:** likes ≥ mean + sd. **Flopping:** likes ≤ mean - sd. If sd = 0 (one post, or all posts equally liked), no post is trending or flopping.
  - The package does this test exactly, in whole numbers: with n posts, sum S and sum of squares Q, a post with x likes is trending when d = n*x - S ≥ 0 and d² ≥ n*Q - S². It's the same test, just without rounding errors at the boundary.
- **Per user and category:**
  - `trending_pct` = 100 × trending / posts;
  - `trending_factor` = (trending - flopping) / (trending + flopping), 0 when both are 0.

  So the factor is -1 with only flopping, 1 with only trending, and 0 when they balance or there are neither.
- **Reposts of Donald Trump** (L-15) are two kinds of posts, both by someone other than Trump:
  - a retruth of one of his own posts (`reposts_trump`, Assignment 4: a lower bound, since only a third of the retruths have their original in our files);
  - a post that quotes one of his own posts, not one of his retruths.

  Trump is `user_id` 27 (`realDonaldTrump`), as in Assignment 4. In the Trump file we still measure each post against its author's normal over all their posts: "the same statistics", just restricted to those posts.
- **Retruths with copied counters** (D4a, L-13): the `_nc` files leave them out everywhere. They don't count as posts, and they aren't in the author's mean and sd.
- **We only use the server's events** (clarification sheet): the result is on `FACT_EVENTS_IS`, and the `_python` files are the same package run on the sample, for checking.

## Files

| File | What it is |
|---|---|
| `Assignment11_SSIS/` | the SSIS project: `Trending_IS.dtsx` (full table), `Trending_python.dtsx` (sample), the shared connection `DW.conmgr`, the project parameter `OutputFolder` |
| `results/trending_IS.csv` | every post: one row per user and category |
| `results/trending_trump_IS.csv` | the posts that repost Trump |
| `results/trending_nc_IS.csv`, `results/trending_trump_nc_IS.csv` | the same without the retruths with copied counters |
| `results/*_python.csv` | the same four files on the sample |
| `results/expected_*_python.csv` | the sample's four files, computed in Python from `dw_csv` before the run, to compare with the package's |
| `Assignment11_check.sql` | read-only: coverage (C1), the four files recomputed with `AVG` and `STDEVP` (C2), edge cases (C3), how often reposts of Trump are liked (C4), a spot check of a few users (C5) |
| `Assignment11_without_repeats.sql` | read-only: the trending and flopping results again without repeated likes, as D4b asks of results that compare users |
| `Assignment11_confident_labels.sql` | read-only, for Assignments 9-11: every per-category result again without the posts whose label has low confidence, with each category's rank in both readings (L-16) |

**Columns** (every file):
- `author_user_key, username, follower_count`;
- `category_key, category_code, category_name`;
- `author_posts, author_mean, author_sd`: the user's normal, over all their posts in that reading;
- `posts, trending, flopping`: the user's posts in the category, and in the Trump file only the reposts of Trump;
- `trending_pct, trending_factor`.

Decimals have 4 places, rounded half up. SSIS writes numbers below 1 without the leading zero (`.5000`), as in Assignments 8-10.

## The data flow (both packages, data flow "Trending")

```
OLE DB Source (5 fact columns) → Lookup Event type → Derived Column "Counters" → Conditional Split "Likes and creations"
→ Aggregate "Per post" → Conditional Split "Real posts" → Lookup Post → Lookup Quoted post → Lookup Quoted author → Lookup Author
→ Derived Column "Trump content and squares" → Multicast "Two readings"
   ├─ every post ──────────────────────────────────┐
   └─ Conditional Split "Without copied counters" ─┴→ for each reading:
        Multicast "Copies" ├─ Aggregate "Per author" → Derived Column "Mean and sd" → Sort "Authors sorted" ─┐
                           └─ Sort "Posts sorted" ──────────────────────────────────────────────────────────┴→ Merge Join "Author normal"
        → Derived Column "Trending flopping" → Multicast "Two files"
             ├─ every post ──────────────────────────────┐
             └─ Conditional Split "Trump posts" ─────────┴→ for each file: Aggregate "Per author and category"
                  → Derived Column "Statistics" → Lookup User → Lookup Category → Sort "Order" → Flat File
```

1. **One row per post.** The source reads five fact columns, with no filter and no logic. Counters (`like`, `created`) keep only likes and creations. *Per post* sums them per post (39.5 million events become 890,277 posts on the server), and *Real posts* keeps the posts created, by a known author.
2. **What the post is.**
   - *Post* adds `has_copied_counters`, `reposts_trump` and `quoted_post_id`.
   - *Quoted post* and *Quoted author* find who wrote the quoted post. They're Lookups set to ignore a missing match, as in Assignment 7, because most posts don't quote anything.
   - *Author* adds the author's `user_id`.
   - The Derived Column sets `trump_post = reposts_trump || (quoted author = 27 && quoted post is not a retruth && author ≠ 27)`, and the square of the likes for the standard deviation.
3. **The user's normal.** *Per author* sums the posts, likes and squared likes. *Mean and sd* computes `mean = S / n` and `sd = √(n*Q - S²) / n`, the population sd from exact sums. A Merge Join on the author (both sides sorted, LDS guide 9.3) puts the normal beside every post, the same trick as Assignments 9 and 10.
4. **Trending and flopping** per post, with the exact test above.
5. **Four files:** each reading splits into every post and the reposts of Trump, then:
   - *Per author and category* counts posts, trending and flopping;
   - *Statistics* computes the percentage and the factor and rounds the mean and sd;
   - two Lookups add the username, followers and category;
   - a Sort orders the rows;
   - each file has its own flat-file connection, whose path is `@[$Project::OutputFolder] + "\\<file>.csv"`.

The heavy part is step 1, on 39.5 million rows (as in Assignment 8). From step 2 on, the flow carries 890,277 posts, so the blocking Sorts are cheap. The Lookups cache their whole reference table: `DIM_POST` twice (929,592 rows), `DIM_USER` six times (twice per post, once per file), `DIM_CATEGORY` four times.

## Running it
1. Pull, close Visual Studio, then open `Assignment11_SSIS/Assignment11_SSIS.slnx`.
2. **Password:** the repository holds none. To run, set the project **and both packages** to *EncryptSensitiveWithUserKey*. Then:
   1. Open `DW.conmgr`, type the password and tick *Save my password*.
   2. Click *Test Connection*, then *OK*.
   3. Save all (Ctrl+Shift+S).
3. **Output folder:** open `Project.params`. `OutputFolder` is `C:\Users\hajar\GitHub\LDS-repo\Assignment 11\results`. Change it if your copy of the repository is elsewhere.
4. Run `Trending_python.dtsx` (seconds), then `Trending_IS.dtsx`. It reads 39.5 million fact rows over the VPN: 10-30 minutes, as Assignments 8-10, plus a minute or two before the first rows while the Lookups load. If the OLE DB Source fails in `PrimeOutput` (0xC0202009), the VPN dropped, so just run it again.
5. In SSMS, run `Assignment11_check.sql` in one window. Compare C2a with the four CSVs' row counts and sums, and C2b with the rows.
6. **Before committing:** set the project **and every package** back to *DontSaveSensitive* and save all.

## Results

**Run on 4 Dec (both packages), checked with `Assignment11_check.sql`:**
- **All eight files match the plain-SQL recomputation (C2b) row by row**, in every column, with one rounding exception: user 19716's mean (800 posts) is exactly 1.35875, which the package rounds half up to 1.3588 and SQL's floating-point `ROUND` to 1.3587. That mean shows in 13 rows of `trending_IS.csv` and 8 of the Trump file.
- **The four sample files match the expected files** we computed in Python before the run.
- **Coverage (C1):** 890,277 posts by 18,672 users, the same as Assignments 7-10.
- **Every-post file:** the same as Diandra's run of 3 Dec in rows and counts.

### Full table (`_IS`)

| File | Rows | Users | Posts | Trending | Flopping | Factor +1 | Factor -1 |
|---|---:|---:|---:|---:|---:|---:|---:|
| `trending_IS` | 54,061 | 18,672 | 890,277 | 57,990 (6.5%) | 9,257 (1.0%) | 15,698 | 2,362 |
| `trending_trump_IS` | 6,619 | 1,386 | 33,498 | 45 | 260 | 38 | 149 |
| `trending_nc_IS` | 53,875 | 18,670 | 884,521 | 71,677 (8.1%) | 10,596 (1.2%) | 16,173 | 2,368 |
| `trending_trump_nc_IS` | 6,615 | 1,385 | 33,471 | 76 | 289 | 61 | 164 |

In `trending_IS`, the other 36,001 rows split into 33,966 with neither a trending nor a flopping post (factor 0) and 2,035 with both (1,270 of them with as many of each, factor 0 too).

**What it shows:**
- **A post trends in 6.5% of cases and flops in 1.0%.** 8,262 users have at least one trending post and 3,217 at least one flopping post.
- **Per category, against each user's own normal:**

  | Category | Posts | Trending | Flopping | Trending without copied counters |
  |---|---:|---:|---:|---:|
  | No text | 4,421 | 15.5% | 2.0% | 9.9% |
  | Campaign | 65,981 | 10.8% | 2.4% | 11.4% |
  | Faith | 36,323 | 8.7% | 1.8% | 10.7% |
  | Justice | 46,215 | 8.2% | 1.0% | 9.6% |
  | Community | 51,619 | 8.1% | 1.1% | 9.5% |
  | Economy | 21,448 | 8.0% | 2.0% | 8.8% |
  | Culture | 38,029 | 7.8% | 2.1% | 9.1% |
  | COVID | 16,527 | 7.6% | 1.0% | 9.3% |
  | Democrats | 64,068 | 7.2% | 1.0% | 8.6% |
  | Election | 27,763 | 6.8% | 0.8% | 8.1% |
  | Foreign affairs | 27,394 | 6.1% | 1.6% | 7.1% |
  | Other | 222,444 | 5.9% | 0.6% | 8.2% |
  | Media | 120,428 | 5.0% | 0.8% | 6.1% |
  | Reactions | 147,617 | 3.8% | 0.6% | 6.0% |

  The order isn't the same as in Assignment 10, which compared categories over all posts. Here each post is compared with its own author: Campaign posts stand out most within an author's output, while Media and Reactions are an author's ordinary posts. No text leads only through the copied counters: without them Campaign (11.4%) and Faith (10.7%) lead, No text falls to 9.9%, and Media (6.1%) and Reactions (6.0%) stay last.
- **Copied counters hide trending posts.** Without them, trending rises from 57,990 to 71,677. A retruth with copied counters carries its original's likes (about 1,150 on average, Assignment 9 C6), and that inflates its author's sd. For example, the user with the most posts (8,267) has sd 44.5 with them and 1.3 without, and 313 of their Reactions posts then trend. 281 users get a different normal.
- **The Trump file:**
  - The 32,813 retruths of Trump get no likes: 32,812 have 0, and the one with likes carries copied counters (C4). With their author's normal above 0, they can only flop: all 260 flopping posts are retruths.
  - The 685 quotes of Trump have likes of their own: 36.2 on average, against 29.6 for other posts, with 29% at 0. 44 of the 45 trending posts are quotes.
  - So reposting Trump's content only gets more likes than a user's usual post when it's a quote.

### Sample (`_python`)

| File | Rows | Users | Posts | Trending | Flopping |
|---|---:|---:|---:|---:|---:|
| `trending_python` | 1,774 | 1,127 | 2,418 | 37 | 18 |
| `trending_trump_python` | 69 | 60 | 72 | 0 | 0 |
| `trending_nc_python` | 1,760 | 1,122 | 2,399 | 32 | 16 |
| `trending_trump_nc_python` | 69 | 60 | 72 | 0 | 0 |

The four files match `expected_*_python.csv`, and the first matches Diandra's run of 3 Dec. The sample has no quotes of Trump among its posts, so its Trump file only has retruths, none trending or flopping. In the sample, 1,087 of the 1,127 users have sd = 0 (Diandra's note): with so few posts per user, the statistic only makes sense on the full table.

**Diandra's run of 3 Dec on the full table** (retruths only, every post): the same 54,061 rows, 57,990 trending and 9,257 flopping; her Trump file had 32,813 posts, 1 trending and 260 flopping.

### Without repeated likes (`Assignment11_without_repeats.sql`, D4b)
Here we count each post's likes without the repeated ones (52% of all likes) and recompute each user's mean and sd the same way. The columns with repeats reproduce the published results exactly (57,990 and 9,257; 45 and 260; the per-category shares).
- **Every post:** trending rises from 57,990 to 65,745 posts (6.5% to 7.4%), flopping from 9,257 to 13,806 (1.0% to 1.6%); 8,197 users have a trending post instead of 8,262. Repeats pile up on a few posts, so they widen a user's sd; without them, more posts stand out on either side.
- **Per category:** the first six keep their places (No text, Campaign, Faith, Justice, Community, Economy), as do Election, Media and Reactions. COVID and Democrats move up one place, Culture down two, Foreign affairs and Other swap. Every trending share rises, by 0.2-1.9 points, and every flopping share by 0.1-0.7.
- **Reposts of Trump:** 49 trending instead of 45, 451 flopping instead of 260. Without repeats the users' normal is lower and tighter, so more of their unliked retruths of Trump fall below it. The conclusion still holds: the retruths flop and the quotes carry the trending posts.

### The per-category results on confident labels (`Assignment11_confident_labels.sql`, L-16)
Without the 39,036 posts whose label has low confidence (4.4% of the posts; Reactions, Other and No text have none), the per-category results of Assignments 9-11 keep their order:
- **Assignment 9** (October 2024) and **Assignment 10:** every category keeps its rank. The largest changes are Economy, 38.6 to 39.6 likes per post and ratio 1.38 to 1.43, Media's ratio, 1.69 to 1.75, and No text's, 9.26 to 9.44, whose own posts are all kept while the other categories lose some.
- **Assignment 11:** three pairs of neighbours swap places (Justice and Community, Economy and Culture, Foreign affairs and Other). No trending or flopping share moves by more than 0.3 points. Campaign stays first among the topics and Reactions last.
- So no conclusion depends on the doubtful labels. We say this in one line in the report.

## Notes for the report
- **Flopping is rare by construction (C3):**
  - Likes per post are very skewed (median 0-4 per category, Assignment 10 C5). Of the 8,479 users with sd > 0, 3,136 have mean - sd below 0, so no post of theirs can fall that low. Flopping is possible for 5,343.
  - 10,193 of the 18,672 users have sd = 0: 8,860 with one post and 1,333 whose posts are all equally liked (mostly none). We list them with factor 0 instead of leaving them out.
  - So a factor near 1 means "the user's hits stand out", not "the user is doing well".
- **Why quotes are in the Trump file (L-15):**
  - A retruth is never liked itself. Its likes are its original's (L-13). Only 1 of the 32,923 retruths of Trump in the warehouse has any like.
  - So with retruths alone the file can only show flopping: a user's retruth of Trump scores 0 against their liked posts. Diandra's run had 1 trending against 260 flopping posts.
  - A quote is the user's own post with Trump's post inside, and it gets likes of its own (36.2 on average, C4). With quotes, the file has 45 trending posts, 44 of them quotes.
- **Edge cases** (C3): users with one post; sd = 0; flopping impossible (mean - sd < 0); factor 0 when trending and flopping balance. We list them in the report with their counts.
- **Copied counters:** a retruth with copied counters can be "trending" only because it carries its original's likes. The `_nc` files show the result without them.
- **The eight dominant retruth rows are not in the Trump file.** They copy Trump's first post, but their original is not in the truths file, so `reposts_trump` = 0 (D4a, L-18; check N5 of Diandra's first version, 3 Dec). With their copied likes they would only add trending posts that are not their authors' own, and the `_nc` file would leave them out anyway.

## Final check

We ran the check scripts again on the final database, and every figure above came out the same: 57,990 trending and 9,257 flopping posts (65,745 and 13,806 without repeats); 45 and 260 among the reposts of Trump; the edge cases of C3 and the confident-label comparison.
