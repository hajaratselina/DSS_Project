# Assignment 15 · Events per account and month (MDX)

**The project text:** for each month, find the total number of events per account and the overall total across all accounts.

**In short:** 33 months (February 2022 – October 2024), each with its total and its accounts: 844,285 account–month rows, 304,800 accounts in all. The busiest month is September 2022: 8,480,226 events by 135,861 accounts, led by TUBA1956 (551,780) and realDonaldTrump (386,076). Without repeats the month has 4,200,049 events and the leaders' counts fall to a tenth (TUBA1956 54,876). Every check equals the SQL.

## How we read it (`DECISIONS.md` Q15, `DECISION_LOG.md` L-22)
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

Run on 9 Dec (cube of 7 Dec, L-20). Q1 and Q2 were saved to files (844,318 and 843,967 rows, not in the repository: they are rebuilt by running the query).

**Checks: all equal.**
- Q3 = SQL C1 on all 35 rows (33 months, Unknown, All): events, events without repeats, accounts, accounts without repeats.
- Q4 = SQL C2: the 5 accounts of September 2022, with and without repeats (and Assignment 14's C8).
- Q1 has 844,318 rows = SQL C3 (844,285 account–month pairs + 33 totals). In every month the account rows add up to the total row and equal Q3's number of accounts; Q2 likewise against Q3's columns without repeats (843,967 rows).
- The monthly totals add up to 38,727,743 events; with the 729,844 of unknown date (Q3, Unknown) they make the 39,457,587 of the fact table.

**By year** (sum of the monthly totals):

| | 2022 | 2023 | 2024 |
|---|---:|---:|---:|
| Events (Q1) | 35,064,112 | 202,295 | 3,461,336 |
| Without repeats (Q2) | 17,568,750 | 144,619 | 2,372,662 |

**The busiest months:** September 2022 (8,480,226 events, 135,861 accounts) and August 2022 (8,106,310; 135,835); in 2024, July (1,350,222; 44,091). The months of 2023 hold 8,039 to 28,508 events each.

**September 2022, the leading accounts:**

| Account | Events (Q1) | Share of the month | Without repeats (Q2) |
|---|---:|---:|---:|
| *Unknown* (unknown acting user) | 1,259,025 | 14.8% | 1,259,025 |
| TUBA1956 | 551,780 | 6.5% | 54,876 |
| realDonaldTrump | 386,076 | 4.6% | 47,943 |
| UltraMAGA2020 | 264,739 | 3.1% | 32,612 |
| angelajwood | 254,217 | 3.0% | 28,537 (6th of the named accounts) |
| Alan0354 | 229,265 | 2.7% | 35,289 (3rd of the named accounts) |

- **Repeats make most of the heavy accounts' activity:** TUBA1956's events fall to 9.9% without repeats, realDonaldTrump's to 12.4%; over all events, 52.3% are first-time (20,634,245 of 39,457,587).
- **The unknown user never repeats** (the load marks repeats only for known users, L3), so its count is the same in Q2, where it is 30.0% of September 2022.

## Notes for the report
- **Coverage, as in Assignments 17 and 18:** the months come from two collections, 2022 and mid-2024, with a trickle in 2023; a month's total measures how much was collected as well as how active the accounts were.
- **The heavy accounts include the users** that Assignment 12 found among the likers of the big accounts (in September 2022: TUBA1956, realDonaldTrump, UltraMAGA2020, angelajwood, Alan0354; Assignment 14 C8); Q2 shows how much of their activity is repeats.
- **The Unknown account** holds the events whose acting user is unknown (1,259,025 in September 2022 alone, Assignment 14 C8); it is listed so that the accounts add up to the month's total.
