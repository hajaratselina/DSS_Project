# Assignment 15 · Events per account and month

**The project text:** for each month, find the total number of events per account and the overall total across all accounts.

**Our answer:** *to fill in after the run:* months, rows, the busiest month and its leading accounts, with and without repeats.

## How we read it (`DECISIONS.md` Q15)
- **Account** = the account of the user who acts (the cube's *Actor* role): `same_account_as` if set, else the user's own id (W5, L-10), so ids that share a username count as one account. The unknown user is one row, *Unknown*: it is not an account, but its events are in every total.
- **Events** are all the event types (creations, likes, retruths, replies), repeats counted as given (D3, D4b).
- **Month** = the month of the event's date, US Eastern (D2). The 729,844 events with an unknown date (L-01) are left out of the monthly rows; Q3 shows them apart, so the totals can be traced.
- **Overall total** = the month's events over all accounts: the cube's *All* member of Actor > Account, listed first in each month.
- **Without repeats** (Q2): D4b gives results that compare users also without repeated events, since 20 users make 62% of the repeats (Assignment 7, C5). Only the slicer changes (`Flags` > `Repeat` = *First time*).

## Files

| File | What it is |
|---|---|
| `Assignment15_query.mdx` | Q1 the result, Q2 the same without repeats, Q3 and Q4 the checks |
| `Assignment15_check.sql` | read-only: C1 equal to Q3, C2 equal to Q4, C3 the number of rows of Q1 |

## The query (Q1)

```mdx
WITH
  SET [Months] AS
      NonEmpty( Filter( [Date].[Calendar].[Month].MEMBERS,
                        [Date].[Calendar].CurrentMember.Name <> "Unknown" ),
                [Measures].[Events] )
SELECT
  { [Measures].[Events] } ON COLUMNS,
  Generate( [Months],
      { ( [Date].[Calendar].CurrentMember, [Actor].[Account].[All] ) }
    + Order( NonEmpty( { [Date].[Calendar].CurrentMember } * [Actor].[Account].[Account].MEMBERS,
                       [Measures].[Events] ),
             [Measures].[Events], BDESC ) ) ON ROWS
FROM [TruthSocial];
```

- **Months:** the Calendar months with events, without *Unknown*. The date dimension also has empty months (2025–2026, for the ARFF posts), so `NonEmpty` keeps only the months with events.
- **Generate** builds the rows month by month: first the month's total (Actor = *All*), then its accounts with events, largest first (`Order … BDESC`). A plain crossjoin of months and accounts would list each month's accounts by key instead.
- **NonEmpty** inside each month keeps only the accounts that acted in it; the account hierarchy has 487,171 members.
- **Q2** is the same query with `WHERE [Flags].[Repeat].[First time]`.

## Running it
1. SSMS > Connect > Analysis Services, `http://131.114.50.57/olap/msmdpump.dll`, Windows Authentication. New Query > MDX, and pick `Group_ID_21_Cube` in the database list of the toolbar.
2. Select Q1 and press F5. The result is large (one row per account and month), so save it with *Results to file* (Ctrl+Shift+F before F5) rather than reading the grid. Then Q2, Q3 and Q4.
3. `Assignment15_check.sql` on the database engine (`131.114.50.57`, `Group_ID_21_DB`): C1 must equal Q3 row by row, C2 equal Q4, and C3's `q1_rows` equal the number of rows of Q1.

## Results

*To fill in after the run.*

## Notes for the report
- **Coverage, as in Assignments 17 and 18:** the months come from two collections, 2022 and mid-2024, with a trickle in 2023; a month's total measures how much was collected as well as how active the accounts were.
- **The heavy accounts include the users** that Assignment 12 found among the likers of the big accounts (in September 2022: TUBA1956, realDonaldTrump, UltraMAGA2020, angelajwood, Alan0354; Assignment 14 C8); Q2 shows how much of their activity is repeats.
- **The Unknown account** holds the events whose acting user is unknown (1,259,025 in September 2022 alone, Assignment 14 C8); it is listed so that the accounts add up to the month's total.
