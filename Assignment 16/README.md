# Assignment 16: Average yearly media storage (MDX)

**The project text:** calculate the average yearly media storage space required, along with the grand total. Use these estimates: JPG 400 KB, PNG 2 MB, GIF 10 MB. Media can be counted every time they are used, or once each. Specify which approach the query implements, and explain how to modify it for the other.

**In short:** the media of the 2022 posts take **72.21 GB** counting a file every time it is used (75,713,536 KB over 756,489 posts), and **51.82 GB** counting each file once (54,338,864 KB). 2022 is the only year with known media, so the average per year and the grand total are both 72.21 GB (every use) or 51.82 GB (each file once). The cube, the MDX and the SQL check give the same numbers.

## How we read it (`DECISIONS.md` Q16, `DECISION_LOG.md` L-22)
- **The estimates are already in the warehouse** (`DECISIONS.md` W8). Each post carries `media_kb` (its files, every time used) and `media_kb_first_use` (a file counts only on the first post that uses it, by creation time). The cube sums them as the measures Media KB and Media KB First Use, and Media GB = KB / 1024² (W8).
- **A year is the year the post was created:** the media sizes are on the post's counted creation (`post_created = 1`, L2), so the Calendar year of that event is the post's year.
- **Our query implements "every use"** (Q16): the storage a platform needs if every post stores its own copy. The other approach is Q2 (below).
- **Media are known only for the 2022 truths posts** (L-02): 2024 and ARFF posts have no media data. Their media are unknown, not zero, so the query keeps only `Flags` > `Media` = "Media known" and averages over the years in which those posts were created. That's only 2022, so the average is the same as the total.

## Files

| File | What it is |
|---|---|
| `Assignment16_query.mdx` | Q1, our approach (every use), and Q2, the other approach (each file once) |
| `Assignment16_check.sql` | read-only: the same numbers in plain SQL on the `_IS` tables |

## The query

```mdx
WITH
  SET [Media Years] AS
      Filter( [Date].[Calendar].[Year].MEMBERS, [Measures].[Posts] > 0 )
  MEMBER [Date].[Calendar].[Average per year] AS Avg( [Media Years] )
  MEMBER [Date].[Calendar].[Grand total]      AS Aggregate( [Media Years] )
SELECT
  { [Measures].[Media KB], [Measures].[Media GB], [Measures].[Posts] } ON COLUMNS,
  { [Media Years], [Date].[Calendar].[Average per year], [Date].[Calendar].[Grand total] } ON ROWS
FROM [TruthSocial]
WHERE [Flags].[Media].[Media known];
```

- **WHERE** slices the cube to the events of posts with known media.
- **Media Years** are the years in which those posts were created (Posts > 0).
- **Average per year** is `Avg` over those years. **Grand total** is `Aggregate` over them, which adds each measure up with its own aggregation (a sum here).

**To switch to the other approach (each file once):** just replace Media KB and Media GB on COLUMNS with Media KB First Use and Media GB First Use (Q2). Nothing else changes.

## Running it
1. SSMS > Connect > Analysis Services, server `http://131.114.50.57/olap/msmdpump.dll`, Windows Authentication. New Query > MDX, database `Group_ID_21_Cube`. Select Q1, F5, then Q2.
2. `Assignment16_check.sql` on the database engine (`131.114.50.57`, `Group_ID_21_DB`).

## Results

Run on 8 Dec (cube redeployed on 7 Dec, L-20).

| | Every use (Q1) | Each file once (Q2) | Posts |
|---|---:|---:|---:|
| 2022 | 75,713,536 KB (72.21 GB) | 54,338,864 KB (51.82 GB) | 756,489 |
| Average per year | 75,713,536 KB (72.21 GB) | 54,338,864 KB (51.82 GB) | 756,489 |
| Grand total | 75,713,536 KB (72.21 GB) | 54,338,864 KB (51.82 GB) | 756,489 |
| SQL check | 75,713,536 KB | 54,338,864 KB | 756,489 |

The 756,489 posts are the 2022 truths posts with media data (756,481 + the 8 dominant posts, Assignment 7 check). Files that are used more than once make up 28% of the every-use total (72.21 against 51.82 GB).

## Notes for the report
- **302 posts with media aren't in the cube:** they have no creation event on the server, so their media (0.27 GB) aren't on any fact row. On all posts of `DIM_POST` the totals are 72.47 GB (every use) and about 52.0 GB (each file once). The cube and this query give 72.21 and 51.82 GB (`DECISIONS.md`, notes for the report, and Assignment 7, `Assignment7_check_facts.sql` F7-F8).
- **Empty isn't zero in the cube.** Our first version used `NonEmpty(years, Media KB)` and averaged over Unknown, 2022 and 2023 (25,237,845 KB). Likes and replies dated 2023 or with an unknown date, on 2022 posts, have no media size. The cube adds them up as 0, not as empty, so `NonEmpty` kept those years. Filtering on Posts > 0 fixes this: it keeps only the years in which posts with known media were created.
- **Why not average over 2022-2024:** dividing by the three years with posts (25.2 million KB a year) would treat the unknown media of 2023 and 2024 as zero storage. The average uses only the years with media data (L-02). If 2024's media were known, the same query would average over both years with no changes.
- **Avg and Aggregate:** `Avg` divides the sum over the set by the number of non-empty cells, while `Aggregate` applies each measure's own aggregation over the set (a sum for these measures), so the grand total stays right for any measure on COLUMNS.

## Final check

We ran `Assignment16_query.mdx` (both queries) and `Assignment16_check.sql` again: 75,713,536 KB (72.21 GB) every use and 54,338,864 KB (51.82 GB) each file once, on 756,489 posts of 2022, in both. Nothing changed.
