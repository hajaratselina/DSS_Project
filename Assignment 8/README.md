# Assignment 8 · Night-day score per user (SSIS)

For each user: posts released at night (20:00–07:59) / posts released by day (08:00–19:59), and the same ratio for likes.

**Package:** `A8_night_day_IS.dtsx` (data flow "Night day score"), on `FACT_EVENTS_IS` (all 39,457,587 events).
`A8_night_day.dtsx` is the same package on `FACT_EVENTS_python` (the sample), used to check the result by hand.

**Flow:** OLE DB Source (6 fact columns, no logic in SQL) → Lookup DIM_TIME (day_night) → Lookup DIM_EVENT_TYPE (code)
→ Derived Column (user + four 0/1 counters) → Conditional Split (posts and likes with a usable hour and a known user)
→ Aggregate per user (sums) → Derived Column (scores) → Lookup DIM_USER (username, followers) → CSV.

**Definitions (DECISIONS Q8, D4b):**
- Posts: the user's `CR` events with `is_repeat = 0` (own posts, retruths included); the user is the author.
- Likes: the `LI` events the user made; the user is the actor. Also given without repeated likes (`like_score_norep`).
- Only events with `time_of_day_usable = 1`; the unknown user (-1) is left out.
- Edge case: a user with 0 day events gets no score (empty), not a division by zero.

**Results:** `A8_night_day_IS.csv` (249,421 users), `A8_night_day_python.csv` (19,633 users, sample).

**Check:** the same totals recomputed with an independent SQL query match the package on both tables:
| | users | posts night | posts day | likes night | likes day |
|---|---|---|---|---|---|
| `_IS` | 249,421 | 321,033 | 569,244 | 10,403,923 | 10,779,249 |
| `_python` | 19,633 | 881 | 1,537 | 194,510 | 195,086 |

The `_IS` posts (321,033 + 569,244 = 890,277) equal the posts created in `FACT_EVENTS_IS` (A7).

**Overall:** posts night/day = 0.56, likes = 0.97: posting follows a daily cycle, liking is almost flat over the hours.
