# Assignment 18: Seasons above the previous year's average (MDX)

**The project text:** for each season, identify the categories where likes exceed the average of the same season in the previous year, and report the increase percentage.

**In short:** 46 season-category pairs: Winter 2023 (3 categories), Winter 2024 (11), Spring 2024 (12), Summer 2024 (all 14) and Autumn 2024 (6). No category passes in Spring, Summer or Autumn 2023. The cube and the SQL check give the same 46 rows.

## How we read it (`DECISIONS.md` Q18, `DECISION_LOG.md` L-22)
- **Season** = season of `season_year` y (December counts with the following winter, W10).
- **The average of the same season in the previous year** = the average likes per category in that season of y-1: its likes divided by the categories with likes (all 14 in every season compared).
- **A category passes** when its likes in season s of y exceed that average, and **% increase** = (likes - average) / average.
- **Likes** = events of type like (the cube's Likes measure, D3), by the date of the like.
- **What we leave out:** the Unknown season and category, and the seasons of 2022, since their previous year is the Unknown year (the -1 date).

## Files

| File | What it is |
|---|---|
| `Assignment18_query.mdx` | the MDX query |
| `Assignment18_check.sql` | read-only: the same 46 rows in plain SQL on the `_IS` tables |

## The query
- **ParallelPeriod** on the Seasons hierarchy (Season Year -> Season) gives the same season one season year earlier: Winter 2024 -> Winter 2023. The `Previous Season` column shows which season each row is compared with.
- **Avg** over the 14 categories of `(Likes, that season)` gives the average.
- **Filter** keeps the pairs above the average. It also checks that the average isn't empty, because in MDX an empty cell counts as 0, so "likes > empty" would be true.
- The SQL check does the same with `season_key - 10` (the season key is `season_year × 10 + season`, L-08).

## Running it
1. SSMS > Analysis Services, `http://131.114.50.57/olap/msmdpump.dll`, Windows Authentication. New Query > MDX, database `Group_ID_21_Cube`, then run `Assignment18_query.mdx`.
2. `Assignment18_check.sql` on the database engine (`131.114.50.57`, `Group_ID_21_DB`).

## Results

Run on 8 Dec. All 46 rows match in MDX and SQL.

| Season (compared with) | Average likes per category a year earlier | Categories above it | Largest increase |
|---|---:|---:|---|
| Winter 2023 (Winter 2022) | 2,698.29 | 3 | Community and greetings, 5,099 likes, +88.97% |
| Winter 2024 (Winter 2023) | 1,539.79 | 11 | Campaign and candidates, 14,581, +846.95% |
| Spring 2024 (Spring 2023) | 1,515.29 | 12 | Campaign and candidates, 37,078, +2,346.93% |
| Summer 2024 (Summer 2023) | 1,964.71 | 14 | Campaign and candidates, 541,125, +27,442.17% |
| Autumn 2024 (Autumn 2023) | 2,639.64 | 6 | Campaign and candidates, 20,980, +694.80% |

## Notes for the report
- **Coverage, as in Assignment 17:** 2023 falls between the two collections and has few events, so 2023's seasons fall below 2022's average and 2024's seasons rise far above 2023's. So the increases mostly show how much was collected.
- **Winter 2023 passes for 3 categories** because Winter 2022 holds only February 2022 (the data start then), so its average is low.
- **Summer 2024** holds most of 2024's events (the election collection), so every category passes, with the largest increases.
- **Copied counters** (L-13): the retruths with copied counters all date from 2022, so they raise the 2022 seasons that 2023 is compared with.

## Final check

We ran `Assignment18_query.mdx` and `Assignment18_check.sql` again: the same 46 season-category pairs in both, with the same likes, averages and increases. Nothing changed.
