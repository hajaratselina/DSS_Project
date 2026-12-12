# Assignment 8: Night-day score per user (SSIS)

**The question:** for each user, (number of posts released 8pm-8am) / (number of posts released 8am-8pm), and the same score for likes.

**In short:** 249,421 users get a score. Over all users, posts at night / posts by day = 0.564, and likes 0.965 (0.947 without repeats). So posting follows a daily cycle, while liking is almost flat across the hours.

**How we read it** (`DECISIONS.md` Q8, D4b, W10):
- **Night is 20:00-07:59 and day is 08:00-19:59, in US Eastern time** (schema v6, D2). The packages read the band from `DIM_TIME.day_night`, so we don't recompute the hours.
- **Posts** are the user's creation events (`CR`) with `is_repeat = 0`. That counts the user's own posts, retruths included (L2), with the user as author (`author_user_key`). The 144,420 second creations of merged post ids are repeats, so they aren't counted.
- **Likes** are the `LI` events the user made (`actor_user_key`). Repeated likes are kept, as the main results do (D4b). Because results that compare users are also shown without repeats, there is a third score, `like_score_norep`.
- **We only count events with a known hour** (`time_of_day_usable = 1`), and we leave out the unknown user (-1).
- **Users are user ids, not merged accounts.** The question asks for a score per user, so the ids that share a username (`same_account_as`, W5) stay separate. Merging them as Q15 does (that query asks per account) would change nothing that matters: in the full table only 6 usernames have more than one id (14 rows), and none of them has posts.
- **Every user is kept, whatever the number of posts.** The package answers the question as asked. The report reads the post scores from 10 posts on, because with 1 or 2 posts a single post decides the score (`Assignment8_check.sql`, N5).
- **No division by zero:** a user with no day posts, or no day likes, gets an empty score. Their counts are still listed.
- **We only use the server's events**, as the clarification sheet says for Assignments 7-21. The main result is on `FACT_EVENTS_IS` (39,457,587 events). The same package on `FACT_EVENTS_python` (the sample) gives a smaller result we can check by hand.

## Files

| File | What it is |
|---|---|
| `Assignment8_SSIS/` | the SSIS project: `NightDay_IS.dtsx` (full table), `NightDay_python.dtsx` (sample), the shared connection `DW.conmgr`, the project parameter `OutputFolder` (`Project.params`) |
| `results/night_day_IS.csv` | the result on the full table, one row per user |
| `results/night_day_python.csv` | the same on the sample |
| `Assignment8_check.sql` | read-only: recomputes the totals with plain SQL (N1), checks the posts against Assignment 7 (N2), counts the edge cases (N3), the overall ratios (N4) and the post scores by minimum number of posts (N5) for the report |
| `Assignment8_spot_check.sql` | read-only: 10 users recomputed one by one, chosen to cover the edge cases, to compare with their rows in the CSVs |

## The data flow (both packages, data flow "Night day score")

```
OLE DB Source (6 fact columns) → Lookup Time (day_night) → Lookup Event type (code)
→ Derived Column "Counters" → Conditional Split "Keep" → Aggregate "Per user"
→ Derived Column "Scores" → Lookup User (username, followers) → Flat File "Results"
```

- **OLE DB Source:** `actor_user_key, author_user_key, event_type_key, time_key, is_repeat, time_of_day_usable` from the fact table. That's the only SQL in the flow, with no filter and no logic.
- **Lookups** (full cache, on the `DW` connection):
  - `DIM_TIME` gives `day_night`;
  - `DIM_EVENT_TYPE` gives the code;
  - `DIM_USER` gives `username` and `follower_count`.

  A key that isn't found fails the package. That can't happen while the foreign keys are trusted (Assignment 7, F6).
- **Counters** (Derived Column):
  - `user_key` = the author for `CR`, the actor otherwise;
  - six 0/1 counters: `post_night`, `post_day`, `like_night`, `like_day`, `like_night_norep`, `like_day_norep`.
- **Keep** (Conditional Split): `post_night + post_day + like_night + like_day > 0 && user_key != -1 && time_of_day_usable`. This drops retruth and reply events, the unknown user and unknown hours.
- **Per user** (Aggregate): group by `user_key`, sum the six counters.
- **Scores** (Derived Column), computed in `DT_R8` and rounded to 4 decimals (`DT_NUMERIC(18,4)`), empty when the day count is 0:
  - `post_score = post_night / post_day`
  - `like_score = like_night / like_day`
  - `like_score_norep = like_night_norep / like_day_norep`
- **Results** (Flat File, UTF-8, comma, `"` qualifier). The path is `@[$Project::OutputFolder] + "\\night_day_IS.csv"` (or `_python`).

**Output columns:** `user_key, post_night, post_day, like_night, like_day, like_night_norep, like_day_norep, post_score, like_score, like_score_norep, username, follower_count`. Scores have 4 decimals (the first run wrote 17 digits and values like `4.577E-4`). SSIS writes a score below 1 without the leading zero (`.6667`), but Python, Excel and SSMS read it as 0.6667.

## Running it
1. Open `Assignment8_SSIS/Assignment8_SSIS.slnx` in Visual Studio. You need *SQL Server Integration Services Projects 2022+*, as for Assignment 7.
2. **Password:** the repository holds none. The committed project and packages are *DontSaveSensitive*. To run, set the project and both packages to *EncryptSensitiveWithUserKey* (a saved password is then stored encrypted for your Windows account only), open `DW.conmgr`, type the group login's password, tick *Save my password*, click *Test Connection*, then *OK* and save all (Ctrl+Shift+S). Visual Studio runs a package from the saved files, so a password that isn't saved doesn't reach the run (login error 0x80040E4D).
3. **Output folder:** open `Project.params` and set `OutputFolder` to the `Assignment 08\results` folder of your copy of the repository. It's the only path in the project.
4. Run `NightDay_python.dtsx` (seconds), then `NightDay_IS.dtsx`. The second reads the 39.5 million fact rows over the VPN.
5. In SSMS, run `Assignment8_check.sql` and `Assignment8_spot_check.sql` and compare them with the CSVs.
6. **Before committing:** set the project **and every package** back to *DontSaveSensitive* and save all. That removes the saved password. The project and its packages must always have the same protection level, or the build fails.

## Results

**Rerun of 2 Dec (Selina), confirmed:** both packages ran clean, and their CSVs match the first run (Diandra, 1 Dec) user by user: the same 249,421 and 19,633 users with the same counts, and every score is her exact ratio rounded half up to 4 decimals (388,284 scores). `Assignment8_check.sql` (N1, N2, N3, N5) and all 10 users of `Assignment8_spot_check.sql` give exactly the figures below.

| | users | posts night | posts day | likes night | likes day | likes night / day without repeats |
|---|---|---|---|---|---|---|
| `_IS` | 249,421 | 321,033 | 569,244 | 10,403,923 | 10,779,249 | 3,925,553 / 4,145,944 |
| `_python` | 19,633 | 881 | 1,537 | 194,510 | 195,086 | 81,086 / 81,816 |

- **The posts add up:** 321,033 + 569,244 = 890,277, the posts created in `FACT_EVENTS_IS` (Assignment 7).
- **Edge cases (`_IS`):**
  - 18,672 users posted. 14,491 of them get a post score. The other 4,181 posted only at night.
  - 234,930 users have no post score, and 74,768 have no like score (no likes by day).
  - 5 users have no username in the user dimension.
- **Overall:** posts 0.564 (posting follows the daily cycle, with about 1 night post for every 1.8 day posts). Likes 0.965, and 0.947 without repeats, so liking is almost flat over the 24 hours.
- **By number of posts (N5):**

  | posts | users | only at night (no score) | median post score (users with a score) | score above 1 (users with a score) |
  |---|---|---|---|---|
  | 1 or more | 18,672 | 4,181 | 0 | 11.3% |
  | 10 or more | 3,760 | 19 | 0.535 | 23.0% |
  | 50 or more | 1,751 | 4 | 0.543 | 20.4% |

  With 1 post or more the median is 0: over half of the users who post have no night post, mostly because they posted once or twice. From 10 posts on the median settles at about 0.54, close to the overall 0.564, and about one user in five with a score posts more at night than by day (the users who post only at night have no score and are counted apart).
- **Cases worth naming:**
  - MichaelDC519: 3 night posts against 6,554 by day (0.0005), which looks like scheduled posting.
  - TheExecutioner: 89 posts, all at night (no score).
  - UltraMAGA2020: 4,310 night against 3,936 day posts (1.10).

## Final check

We ran the check scripts again on the final database, and every figure above came out the same: 249,421 users with a score; posts 0.564, likes 0.965 (0.947 without repeats); the N5 table and the spot checks.
