# Assignment 19: Which topics get more engagement than their share of the posts (MDX)

**The project text:** propose and solve a non-trivial, insightful query, and justify it analytically in the report.

**Our question:** in each year, which categories get more engagement (likes, retruths and replies) than their share of the posts would give them, and did that change from 2022 to 2024? Leslie asked the question and wrote the first version (engagement per creation event, per year and category). We kept her question and changed how it's measured (`DECISION_LOG.md` L-25).

**In short:** for every year and category, the share of the year's posts, the share of the year's engagement, and the engagement index (one share over the other). An index above 1 means the category gets more engagement than its share of the posts. In 2022 the political and news topics got more than their share (Election 2.20, Campaign 2.03, Justice 1.79, Media 1.52) and the everyday ones less (Reactions 0.36, Culture 0.49, Community 0.50). By 2024 most of that edge was gone: Campaign and candidates grew to 32% of the posts but got only about its share of the engagement (0.97), Election fell to 1.17 and Justice to 0.95, while Community and greetings went to the top (1.69) and Media stayed above 1 (1.44). No text's 13.02 in 2022 comes from the copied counters (1.14 without them). The cube and the SQL check give the same numbers.

## Why it's interesting
- Assignments 10 and 13 show that engagement is very uneven between categories and posts, but over the whole period. Assignment 17 shows that the categories' share of the events moves a lot from 2022 to 2024 (Campaign 6.9% -> 31.3%). This query puts the two together: does a topic get attention because it's posted a lot, or because each post gets more?
- Raw engagement per post can't be compared across years: it moves with how much was collected (two collections, 2022 and 2024, and very little in 2023, Assignment 17). Within one year both shares come from the same collection, so the index compares categories on equal terms, and 1 is always that year's average.

## How we read it (`DECISIONS.md` Q19, `DECISION_LOG.md` L-25)
- **Posts** = the cube's `Posts` measure: counted creations (`post_created = 1`, retruths included, L2), 890,277 in all. Not every `CR` event: those also count the 144,420 repeated creations of merged post ids (1,034,697 in all).
- **Engagement** = the cube's `Engagement` measure: likes + retruths + replies, repeats counted as given (D3, D4b). Q2 gives the same without repeats.
- **Year** = the year of the event's date (US Eastern, D2). A post counts in the year it was created, a like in the year it was given.
- **Engagement index** = (category's engagement / year's engagement) / (category's posts / year's posts). It is the same as the category's engagement per post over the year's engagement per post.
- **Year totals** are over every category, the Unknown one included (the *All* member).
- **What we leave out:** the Unknown year (729,844 events with an unknown date, no posts, L-01) and the Unknown category (one event of 2022). A category with engagement but no posts in a year gets an empty index.

## Files

| File | What it is |
|---|---|
| `Assignment19_query.mdx` | the MDX: Q1 the index, Q2 without repeats, Q3 the totals, Q4 the index of 2022, 2023 and 2024 side by side |
| `Assignment19_check.sql` | read-only: C1-C4 give the same as Q1-Q4 in plain SQL on the `_IS` tables. C5 and C6 are two readings for the report that the cube can't give |

## The query
- **Year Posts, Year Engagement:** the tuple `(measure, [Category].[Category].[All])` gives the year's total on every category row.
- **Post Share, Engagement Share, Engagement Index:** the two shares and their ratio, each with `IIF` so an empty or 0 denominator gives an empty cell, not an error.
- **Rows:** `Generate` over the known years: first the year's total (Category = *All*, index 1), then its categories with events, highest index first (`Order ... BDESC`). The known years are `NonEmpty` on Events, as in Assignment 17, so 2025 (days in the date dimension with no events) doesn't show up.
- **Q2** is Q1 with `WHERE [Flags].[Repeat].[First time]`. The posts stay the same, since a counted creation is never a repeat (L2).
- **Q4** fixes the year in the tuple (`[Date].[Calendar].[Year].&[2022]`) to put the three years in columns, and orders the categories by the change of the index from 2022 to 2024.
- **The SQL check** computes the shares with `SUM(...) OVER (PARTITION BY year)` on the per-category counts.

## Running it
1. SSMS > Analysis Services, `http://131.114.50.57/olap/msmdpump.dll`, Windows Authentication. New Query > MDX, database `Group_ID_21_Cube`, then run Q1-Q4 of `Assignment19_query.mdx` one at a time.
2. `Assignment19_check.sql` on the database engine (`131.114.50.57`, `Group_ID_21_DB`), C1-C6 one at a time.
3. What should match: Q1 = C1 (Q1 has the 3 year totals on top), Q2 = C2, Q3 = C3, Q4 = C4. Q3 should give the posts of Assignment 14 C5 (761,250 in 2022, 12,740 in 2023, 116,287 in 2024, none in the Unknown year) and 38,422,890 engagement events in all (Assignment 14 C4).

## Tested on the sample
Before the server run we loaded the sample events of `dw_csv` (716,643, the `_python` copy) into SQLite and ran the SQL check there. C1, C2, C5 and C6 gave the same rows as a separate Python computation of the definitions above (70 rows each, every value equal), C3's years add up to all the sample's posts and engagement, and C4 equals C1's indexes of 2022 and 2024. The sample's numbers aren't results (it has events up to 2026 and few posts per category), it only checks the logic.

## Results

Run on 14 Dec. Q1-Q4 match C1-C4 on every row.

**Each year's total (Q3 = C3):**

| Year | Posts | Engagement | Engagement per post | Engagement without repeats |
|---|---:|---:|---:|---:|
| Unknown | 0 | 729,844 | - | 548,214 |
| 2022 | 761,250 | 34,302,525 | 45.06 | 16,807,500 |
| 2023 | 12,740 | 188,328 | 14.78 | 131,879 |
| 2024 | 116,287 | 3,202,193 | 27.54 | 2,256,375 |
| All | 890,277 | 38,422,890 | 43.16 | 19,743,968 |

**The index by category, 2022 to 2024 (Q4 = C4)**, biggest rise first:

| Category | Post share 2022 | Post share 2024 | Index 2022 | Index 2023 | Index 2024 | Change |
|---|---:|---:|---:|---:|---:|---:|
| Community and greetings | 4.84% | 11.59% | 0.50 | 2.14 | 1.69 | +1.18 |
| Reactions | 18.90% | 3.03% | 0.36 | 1.00 | 0.58 | +0.21 |
| Faith, family and social issues | 3.57% | 7.10% | 0.84 | 0.98 | 0.92 | +0.08 |
| Culture, sports and entertainment | 4.80% | 1.15% | 0.49 | 0.52 | 0.55 | +0.06 |
| COVID and health | 1.92% | 1.24% | 0.81 | 0.52 | 0.85 | +0.03 |
| Other (general comment) | 28.43% | 4.57% | 0.65 | 0.52 | 0.59 | -0.06 |
| Media, news links and big tech | 14.81% | 5.66% | 1.52 | 1.16 | 1.44 | -0.07 |
| Foreign affairs and war | 2.65% | 5.32% | 1.11 | 0.69 | 0.78 | -0.33 |
| Economy, energy and border | 2.35% | 2.59% | 1.50 | 0.96 | 0.91 | -0.59 |
| Biden, Democrats and the left | 6.19% | 13.34% | 1.50 | 0.76 | 0.72 | -0.77 |
| Justice, FBI and conspiracy theories | 4.61% | 8.19% | 1.79 | 0.65 | 0.95 | -0.84 |
| Election and January 6 | 3.13% | 2.88% | 2.20 | 0.70 | 1.17 | -1.03 |
| Campaign and candidates | 3.41% | 32.17% | 2.03 | 1.20 | 0.97 | -1.06 |
| No text / media only | 0.38% | 1.16% | 13.02 | 0.49 | 0.92 | -12.10 |

The change is worked out before rounding, so it can differ by 0.01 from the rounded indexes.

**The same index read four ways** (Q1, Q2 without repeats, C5 without the retruths with copied counters, C6 by the year the post was created):

| Category | 2022 | no repeats | no copied counters | by creation year | 2024 | no repeats | by creation year |
|---|---:|---:|---:|---:|---:|---:|---:|
| No text / media only | 13.02 | 8.34 | 1.14 | 12.99 | 0.92 | 0.90 | 0.85 |
| Election and January 6 | 2.20 | 1.84 | 1.89 | 2.20 | 1.17 | 1.16 | 1.12 |
| Campaign and candidates | 2.03 | 1.93 | 2.12 | 2.04 | 0.97 | 0.98 | 1.02 |
| Justice, FBI and conspiracy theories | 1.79 | 1.66 | 1.75 | 1.79 | 0.95 | 0.91 | 0.90 |
| Media, news links and big tech | 1.52 | 1.61 | 1.66 | 1.52 | 1.44 | 1.35 | 1.32 |
| Economy, energy and border | 1.50 | 1.53 | 1.64 | 1.50 | 0.91 | 0.95 | 0.83 |
| Biden, Democrats and the left | 1.50 | 1.48 | 1.50 | 1.50 | 0.72 | 0.80 | 0.69 |
| Foreign affairs and war | 1.11 | 1.15 | 1.12 | 1.10 | 0.78 | 0.82 | 0.70 |
| Faith, family and social issues | 0.84 | 0.98 | 1.05 | 0.84 | 0.92 | 0.87 | 0.92 |
| COVID and health | 0.81 | 0.97 | 1.02 | 0.81 | 0.85 | 0.86 | 0.77 |
| Other (general comment) | 0.65 | 0.69 | 0.72 | 0.65 | 0.59 | 0.54 | 0.60 |
| Community and greetings | 0.50 | 0.53 | 0.49 | 0.52 | 1.69 | 1.69 | 1.71 |
| Culture, sports and entertainment | 0.49 | 0.59 | 0.62 | 0.49 | 0.55 | 0.56 | 0.59 |
| Reactions | 0.36 | 0.36 | 0.33 | 0.36 | 0.58 | 0.54 | 0.71 |

C5 changes nothing in 2023 and 2024: the retruths with copied counters are all from 2022.

## Notes for the report
- **What the index shows:** in 2022 the political and news topics got more than their share of the engagement, and the everyday posts (reactions, greetings, culture) less. In 2024 Campaign and candidates was a third of all posts, but each post got about the year's average. More posting on a topic didn't bring more engagement per post. The topics that kept an edge in 2024 were Community and greetings and Media, news links and big tech. These readings hold without repeats and by creation year (the third table).
- **Copied counters** (L-13): the retruths with copied counters carry their original's engagement, and they all date from 2022. They hold 94.8% of No text's likes (Assignment 10), so No text's 2022 index is mostly theirs: 13.02 with them, 1.14 without (C5). Without them the order of the other 2022 categories hardly changes (Campaign 2.12 is first).
- **Event date against creation date:** a like given in 2023 on a post of 2022 counts in 2023's engagement but in 2022's posts (as in Assignment 16). That matters most in 2023, which has few posts of its own. C6 gives the index by the year the post was created. It also uses the 729,844 events with an unknown date, because their post's date is known, so its years add up to all 38,422,890 engagement events. For 2022 and 2024 it gives almost the same indexes. For 2023 it doesn't (Community and greetings 2.14 by the like's date, 1.08 by the post's), so 2023 can't be read on its own. The cube can't do this, as it has no post dimension (W16).
- **2023 is small** (12,740 posts), and its engagement is partly on 2022 posts (the note above), so 2022 and 2024 are the years to compare.
- **Why the index and not engagement per creation:** Leslie's first version divided the engagement by all `CR` events, so the merged ids' repeated creations counted as posts. Those are 142,856 of 2024's 259,143 creation events (Q3: events minus engagement minus posts, per year), so her 2024 values were cut almost in half. Her values also fell in 2023 and 2024 mostly because less was collected in those years. The index answers her question within each year, where that doesn't get in the way.

## Final check

We ran Q1-Q4 of `Assignment19_query.mdx` and C1-C6 of `Assignment19_check.sql` on 14 Dec. Q1 = C1 and Q2 = C2 on all 42 rows, Q4 = C4 on all 14, Q3 = C3 on all 5, every value equal to two decimals. Q3 matches Assignment 14's C4 and C5 (890,277 posts, 38,422,890 engagement events, and 761,250, 12,740 and 116,287 posts by year). C6's years add up to the 38,422,890 engagement events. Two things that look odd but aren't: in 2023 Other and Culture tie at 0.52 and come in a different order in MDX and SQL, and C4 ends with SQL Server's note *Null value is eliminated by an aggregate*, which comes from the `MAX(CASE ...)` that puts the years side by side.
