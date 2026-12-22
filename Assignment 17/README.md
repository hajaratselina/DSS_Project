# Assignment 17: Events per category against the previous year (MDX)

**The project text:** for each category, calculate the percentage change in the total number of events compared to the previous year.

**In short:** 42 rows, the 14 categories in 2022, 2023 and 2024. Every category falls by 95-99.9% in 2023 and rises again in 2024 (+804% to +2,269%). The cube and the SQL check give the same 42 rows.

## How we read it (`DECISIONS.md` Q17, `DECISION_LOG.md` L-22)
- **Events** are all the event types (creations, likes, retruths, replies) on the posts of the category, by the year of the event.
- **Previous year** is the year before on the Calendar hierarchy (`PrevMember` at the Year level): 2024 against 2023, 2023 against 2022.
- **2022 has no change:** its previous member is the Unknown year (the -1 date, which sorts first, L-20), so the query leaves it empty instead of comparing with unknown dates.
- **We leave out the Unknown year and the Unknown category:** they aren't really a year or a category (one event has an unknown category, as in Assignments 9-11).
- **% change** = (events - events of the previous year) / events of the previous year.

## Files

| File | What it is |
|---|---|
| `Assignment17_query.mdx` | the MDX query |
| `Assignment17_check.sql` | read-only: the same 42 rows in plain SQL on the `_IS` tables |

## The query
- **Known Years:** the Calendar years without Unknown.
- **Events Previous Year:** the events of the same category one year earlier, `([Measures].[Events], CurrentMember.PrevMember)`, empty when the previous member is Unknown.
- **Change %:** the change, empty when there is no previous year.
- **Rows:** `NonEmpty(categories × years, Events)`. We didn't use the `NON EMPTY` keyword: it looks at every column, so 2025 (days in the date dimension with no events) showed up just because its previous year, 2024, has events.

## Running it
1. SSMS > Analysis Services, `http://131.114.50.57/olap/msmdpump.dll`, Windows Authentication. New Query > MDX, database `Group_ID_21_Cube`, then run `Assignment17_query.mdx`.
2. `Assignment17_check.sql` on the database engine (`131.114.50.57`, `Group_ID_21_DB`).

## Results

Run on 8 Dec. All 42 rows match in MDX and SQL. A few of them:

| Category | 2022 | 2023 (change) | 2024 (change) |
|---|---:|---:|---:|
| Biden, Democrats and the left | 3,228,784 | 17,748 (-99.45%) | 353,225 (+1,890.22%) |
| Campaign and candidates | 2,407,275 | 48,827 (-97.97%) | 1,084,235 (+2,120.56%) |
| Community and greetings | 874,952 | 41,931 (-95.21%) | 659,972 (+1,473.95%) |
| Media, news links and big tech | 7,825,955 | 19,971 (-99.74%) | 273,493 (+1,269.45%) |
| Reactions | 2,509,799 | 3,961 (-99.84%) | 60,141 (+1,418.33%) |

## Notes for the report
- **The swings come from how the data was collected:** the events come from two collections, one in 2022 and one around the 2024 election. 2023 falls between them and has few posts (12,740 against 761,250 in 2022 and 116,287 in 2024, Assignment 14 C5), so every category falls in 2023 and rises in 2024. So the changes compare how much was collected, not how activity changed.
- **The more useful comparison** is the share of each category within a year: Campaign and candidates rises from 6.9% of 2022's events to 31.3% of 2024's, while Media, news links and big tech falls from 22.3% to 7.9%.
- **PrevMember and the Unknown member:** because Unknown sorts first, `PrevMember` on 2022 lands on it, so the query checks the name and leaves the change empty.

## Final check

We ran `Assignment17_query.mdx` and `Assignment17_check.sql` again: the same 42 rows in both, with every change matching to two decimals (2023 from -99.91% to -95.21%, 2024 from +803.98% to +2,268.79%). Nothing changed.
