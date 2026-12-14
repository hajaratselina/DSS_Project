# Assignment 12: The accounts with a million followers: reach and who likes them (SSIS)

**The project text:** define an interesting query focused on one or a few accounts with many followers, answer it in SSIS, and explain why it's interesting.

**Our query (`DECISIONS.md` Q12, `DECISION_LOG.md` L-17):** for every account with at least **1,000,000 followers**:
- **Reach:** how many posts it published and how many likes they got, per post and per 1,000 followers;
- **Audience concentration:** how many different users liked it, and how much of its engagement comes from a small core. That is the share of its likes given by its 10 most active likers, and the share that are repeated likes.

A second file names each account's top 10 likers.

**In short:** 12 accounts have a million followers. People (Trump, his sons, Scavino) get 0.63-1.07 likes per post per 1,000 followers, media brands 0.15-0.34. On every account the same 10 heavy likers give 36-44% of the known likes, almost all through repeats: counting each liker once per post, the top 10's share is 1.2-8.4%.

## Why it's interesting
- **Followers aren't engagement.** A follower count is the size of the potential audience. Likes show who actually reacts. Dividing likes per post by the followers puts accounts of different sizes on one scale, and separates the people (Trump and his family, his staff) from the media brands (NewsMax, Hannity, Bongino, BabylonBee), which post far more but get fewer likes per post.
- **Broad support or a few super-fans?** On a small platform, a big account's success could depend on a handful of very active users. Earlier results already pointed that way: 20 users hold 62% of all repeated events (Assignment 7, C5). The top-10 share and the repeat share measure this per account, and the second file shows whether the same super-fans sit at the top of every big account.
- **It uses the user dimension in both of its roles:** the author of the post (the big account) and the user who likes it.

## How we read it
(`DECISIONS.md` Q12, `DECISION_LOG.md` L-17)
- **A big account** has `follower_count` ≥ 1,000,000 in `DIM_USER`: 12 accounts. The follower count is the profile snapshot of 2022 (Assignment 1). We list every one of them, even an account with no posts on the server (`FoxNews`): dimension rows without facts are allowed (clarification sheet).
- **Reach:**
  - `posts`: the account's posts, `post_created = 1` (one per post, retruths included, L2).
  - `likes`: the `LI` events on them, every date, repeats counted (D3, D4b).
  - `likes_per_post` and `likes_per_post_per_1k_followers` = likes per post × 1,000 / followers.
  - `posts_nc`, `likes_nc`, `likes_per_post_nc`: the same without the retruths with copied counters (D4a, L-13).
- **Audience** (only likes by a known user, since the server's unknown user -1 can't be told apart):
  - `likes_known`, `distinct_likers`, and `likes_per_liker` = likes_known / distinct_likers.
  - `top10_likes`: the likes given by the 10 users who liked the account most; `top10_pct` = its share of `likes_known`. Users tied in 10th place don't change the sum.
  - `repeat_likes`, `repeat_pct`: likes that repeat a (post, user) pair already liked (`is_repeat = 1`).
  - **Without repeats** (D4b, results that compare users): `likes_known_norep` = the distinct (post, liker) pairs; `top10_posts_liked` = the distinct posts liked by the top 10 likers **ranked by distinct posts liked**, a ranking of its own (it can hold different users from the top 10 by likes: on Donald Jr., rumble and Scavino it gives 2,670, 1,673 and 3,217, against 2,669, 1,666 and 3,211 for the top 10 by likes); `top10_norep_pct` = that number as a share of `likes_known_norep`.
- **Top likers file:** each liker's `rank` = 1 + the number of likers with more likes on that account, so tied likers share a rank and an account can list more than 10 rows. `posts_liked` = the distinct posts of the account the user liked.
- Ratios and shares (in %) are rounded to 4 decimals. They are empty when their denominator is 0.
- **We only use the server's events** (clarification sheet): the result is on `FACT_EVENTS_IS`, and the `_python` files are the same package run on the sample, for checking.

## Files

| File | What it is |
|---|---|
| `Assignment12_SSIS/` | the SSIS project: `BigAccounts_IS.dtsx` (full table), `BigAccounts_python.dtsx` (sample), the shared connection `DW.conmgr`, the project parameter `OutputFolder` |
| `results/big_accounts_IS.csv` | one row per account with a million followers: reach and audience |
| `results/top_likers_IS.csv` | each account's top 10 likers |
| `results/*_python.csv` | the same two files on the sample |
| `results/expected_*_python.csv` | the sample's two files, computed in Python from `dw_csv` before the run, to compare with the package's |
| `Assignment12_check.sql` | read-only: coverage (C1), both files recomputed with window functions (C2, C3), the super-likers shared between accounts (C4), the same measures for every account with 100,000+ followers by band (C5) |

**Columns:**
- `big_accounts`: `author_user_key, username, follower_count, following_count, posts, likes, likes_per_post, likes_per_post_per_1k_followers, posts_nc, likes_nc, likes_per_post_nc, likes_known, distinct_likers, likes_per_liker, top10_likes, top10_pct, repeat_likes, repeat_pct, likes_known_norep, top10_posts_liked, top10_norep_pct`, sorted by followers, largest first.
- `top_likers`: `author_user_key, username, rank, liker_user_key, liker_username, liker_follower_count, likes, posts_liked`, sorted by the account's followers, then rank.

SSIS writes numbers below 1 without the leading zero (`.5508`), as in Assignments 8-11.

## The data flow (both packages, data flow "Big accounts")

```
OLE DB Source (6 fact columns) → Lookup Event type → Derived Column "Counters" → Conditional Split "Likes and creations"
→ Lookup Author (followers) → Conditional Split "Big accounts" → Lookup Post (copied counters) → Derived Column "Without copied counters"
→ Multicast
   ├─ Aggregate "Per account" → Sort ──────────────────────────────────────────────────────────────┐
   └─ Conditional Split "Known likers" → Aggregate "Per liker" → Multicast "Likers"                  │
        ├─ Aggregate "Likers per account" → Sort ─────────────────────────────────────────────────┤
        ├─ Top 10 by likes:        Aggregate "Histogram" → self Merge Join → Aggregate "Rank" ─────┤
        ├─ Top 10 by posts liked:  the same steps, ranked on posts liked ──────────────────────────┤
        └─ Merge Join with "Rank" → Conditional Split rank ≤ 10 → Lookups (names) → Sort → top_likers.csv
OLE DB Source "Accounts" (DIM_USER) → Conditional Split ≥ 1,000,000 → Sort ─→ 4 Merge Joins (left) ─┘
→ Derived Column "Ratios" → Sort → big_accounts.csv
```

1. **The big accounts' events.** The source reads six fact columns, with no filter and no logic. *Counters* marks likes, creations, likes by a known user, repeated likes and known likes that aren't repeats. *Big accounts* keeps the events on posts whose author has a million followers or more, and *Without copied counters* zeroes the counters of the retruths with copied counters for the `_nc` columns.
2. **Per account:** an Aggregate sums the counters.
3. **Per account and liker:** an Aggregate gives each known liker's likes and distinct posts liked on that account. A second Aggregate counts the likers.
4. **The top 10 without a window function.** SSIS has no `RANK()`, so we find the top 10 with native components:
   - *Histogram* groups an account's likers by their number of likes: value v, and n likers with v likes.
   - A Merge Join pairs every value with every other value of the same account (both inputs sorted, LDS guide 9.3), and an Aggregate sums the likers above each value: `above` = the likers with more than v likes.
   - The value is in the top 10 when `above` < 10, with min(n, 10 - above) of its likers, so `top10_likes` = Σ min(n, 10 - above) × v.
   - The same `above` gives each liker's rank, `above + 1`, for the second file.

   The histogram is small (one row per distinct number of likes), so the self-join stays small even for Trump's likers. The simpler option, a Sort by likes plus a Script Component that numbers the rows, needs code in a script. The project asks for native components where possible (L-17), and the histogram also gives tied likers the same rank.
5. **File 1:** every big account from `DIM_USER`, Merge-Joined (left) with the four results, so an account without posts keeps a row with zeros; *Ratios* computes the ratios and shares.

## Running it
1. Pull, close Visual Studio, then open `Assignment12_SSIS/Assignment12_SSIS.slnx`.
2. **Password:** the repository holds none. To run, set the project **and both packages** to *EncryptSensitiveWithUserKey*. Then:
   1. Open `DW.conmgr`, type the password and tick *Save my password*.
   2. Click *Test Connection*, then *OK*.
   3. Save all (Ctrl+Shift+S).
3. **Output folder:** open `Project.params`. `OutputFolder` is `C:\Users\hajar\GitHub\LDS-repo\Assignment 12\results`. Change it if your copy of the repository is elsewhere.
4. Run `BigAccounts_python.dtsx` (seconds), then `BigAccounts_IS.dtsx`. It reads 39.5 million fact rows over the VPN: 10-30 minutes, as Assignments 8-11. If the OLE DB Source fails in `PrimeOutput` (0xC0202009), the VPN dropped, so just run it again.
5. In SSMS, run `Assignment12_check.sql` in one window. Compare C2a with the column sums of `big_accounts_<copy>.csv`, C2b with its rows, and C3 with `top_likers_<copy>.csv`. Save C4 and C5 for the report.
6. **Before committing:** set the project **and every package** back to *DontSaveSensitive* and save all.

## Results

Run on 5 Dec. **Every file matches its check:**
- The sample's two files match the ones we computed in Python before the run, on every value (`expected_*_python.csv`).
- On the full table, `Assignment12_check.sql` C2a gives the column sums of `big_accounts_IS.csv` exactly: 12 rows, 8,599 posts, 6,969,024 likes, 5,922,779 known likes, 236,709 likers (summed over the accounts), 2,226,525 top-10 likes, 3,952,677 repeated likes, 69,951 top-10 posts liked. C2b and C3 give the same rows as the two files.
- The likes of each account's top likers in `top_likers_IS.csv` add up to its `top10_likes`. On the full table no two likers tie at the 10th place, so the file has exactly 10 rows per account with posts (110).

### Full table (`_IS`): the 12 accounts

| Account | Followers | Posts | Likes per post | per 1,000 followers | Likers | Top 10 likers' share | Repeated likes | Top 10 share without repeats |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| realDonaldTrump | 4,027,829 | 1,261 | 3,281.5 | 0.81 | 110,574 | 35.8% | 72.4% | 1.2% |
| DonaldJTrumpJr | 2,524,434 | 283 | 1,601.6 | 0.63 | 19,966 | 38.9% | 68.7% | 2.2% |
| truthsocial | 2,375,491 | 1 | 1,026.0 | 0.43 | 302 | 54.7% | 66.1% | 3.3% |
| dbongino | 1,955,706 | 556 | 386.6 | 0.20 | 10,902 | 40.7% | 55.2% | 6.2% |
| BabylonBee | 1,809,193 | 1,258 | 381.9 | 0.21 | 19,601 | 40.4% | 54.9% | 6.4% |
| EricTrump | 1,727,967 | 85 | 1,848.6 | 1.07 | 8,840 | 40.5% | 70.4% | 2.1% |
| NewsMax | 1,511,293 | 963 | 220.0 | 0.15 | 9,937 | 35.7% | 48.1% | 8.4% |
| DineshDSouza | 1,491,112 | 2,507 | 238.5 | 0.16 | 22,807 | 39.2% | 54.7% | 6.2% |
| seanhannity | 1,288,592 | 1,171 | 285.7 | 0.22 | 14,182 | 44.2% | 53.2% | 8.3% |
| rumble | 1,142,497 | 178 | 388.8 | 0.34 | 4,880 | 42.4% | 58.5% | 6.8% |
| DanScavino | 1,083,739 | 336 | 924.1 | 0.85 | 14,718 | 40.9% | 65.1% | 3.5% |
| FoxNews | 1,035,056 | 0 | | | 0 | | | |

Shares are of the likes by known users, about 85% of each account's likes.

- **People get more likes than brands, even per follower.** Trump, his sons and Scavino get 0.63-1.07 likes per post per 1,000 followers. The media brands (NewsMax, D'Souza, Bongino, BabylonBee, Hannity, Rumble) get 0.15-0.34, although they post far more (D'Souza 2,507 posts). Eric Trump turns followers into likes best (1.07), Trump himself has the most likes per post (3,281). `FoxNews` has a profile with a million followers but no posts on the server.
- **Ten users give over a third of the likes, on every account.** The 10 most active likers give 36-44% of the likes by known users (55% on `truthsocial`'s single post). And they are **the same users on every account** (C4): Alan0354 and a1java are in the top 10 of all 11 accounts with posts; TUBA1956, UltraMAGA2020, karaleigh729 and realDonaldTrump in 10; WarriorNurse and MichaelDC519 in 9. TUBA1956 alone gives 7.3% of all known likes on the big accounts (432,890).
- **The concentration comes from repeats.** These users like most posts of each account (each of the top 10 likers liked 71-98% of the account's posts, the lowest on NewsMax, rumble and Hannity; the exceptions are D'Souza, 55-58%, and `truthsocial`, whose single post all ten liked), and each post many times: TUBA1956 liked Trump's posts 246,763 times, 217 times per post liked. Without repeats every user counts once per post. Ranked that way (a top 10 of its own, by distinct posts liked), the top 10's share falls to 1.2-8.4%. Repeated likes are 48-72% of the known likes, highest on the people's accounts (Trump 72.4%, Eric 70.4%, Donald Jr. 68.7%).
- **Copied counters hardly matter here:** only 4 of Eric Trump's posts are retruths with copied counters (15,050 likes). Every other account has none.
- **Big accounts against slightly smaller ones** (C5, pooled per follower band, accounts with posts):

| Band | Accounts | Posts | Likes per post | Top 10 likers' share | Repeated likes | Likes per liker |
|---|---:|---:|---:|---:|---:|---:|
| 1 M+ | 11 | 8,599 | 810.4 | 37.6% | 66.7% | 25.0 |
| 500 k - 1 M | 26 | 13,112 | 258.5 | 41.6% | 52.8% | 16.6 |
| 250 k - 500 k | 29 | 11,784 | 140.2 | 43.5% | 50.5% | 14.6 |
| 100 k - 250 k | 84 | 32,107 | 76.3 | 44.1% | 47.3% | 12.2 |

  The top 10's share is about the same in every band, so a small core isn't special to the biggest accounts. What grows with the followers is the share of repeats and the likes per liker: the larger the account, the more often its core likes the same post again.

**How to read it (for the report).** The pattern fits how the events were generated (F1): the like events follow each post's counter, and the repeats fall on a small pool of heavy users, the same pool for every account (Assignment 7, C5: 20 users hold 62% of all repeated events). One of them is the `realDonaldTrump` account itself, which likes every other big account with posts. So the query shows more about this dataset than about real users. Counting each user once per post (without repeats), the big accounts' audiences are broad: no 10 users give more than 8.4% of an account's (post, user) pairs. Both readings are in the file, and we give both in the report.

### Sample (`_python`)
The sample holds only 91 of the big accounts' creation events, and 92% of its likes on them fall on Trump's ARFF posts, which the server doesn't have (D6), so it's only useful for checking the package. Its two files match the Python result: 12 accounts, 91 posts, 171,895 likes, 146,246 known likes, 111 top-liker rows (ties included).

## Notes for the report
- **The follower count is one snapshot** (the profile scrape of 2022), so `likes_per_post_per_1k_followers` compares accounts with each other. It isn't a real engagement rate. The 2022 counters, and so the likes, are compressed (F2).
- **Likes by the unknown user** (-1, about 15% of the server's likes) count in `likes` but not in the audience columns, which need a known user.
- **Copied counters:** a retruth with copied counters carries its original's likes (L-13). The `_nc` columns show the reach without them.
- **The cut at a million followers** gives the few accounts the question asks for. C5 gives the same measures for every account with 100,000+ followers, by band, to show whether the million-follower accounts differ from slightly smaller ones.

## Final check

We ran the check scripts again on the final database, and every figure above came out the same: 12 big accounts, 8,599 posts, 6,969,024 likes; the per-account table, the top likers and the bands of C5.
