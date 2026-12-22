# Assignment 20: Reaction to the shooting of 13 July 2024 (Power BI)

**The project text:** create a plot or dashboard of your choice that helps highlight meaningful behaviour in the reaction to a specific, relevant event in the dataset.

**In short:** a one-page Power BI dashboard on the shooting at Trump's rally on 13 July 2024 (18:11 US Eastern), followed by the Republican National Convention (15-18 July). Engagement (likes, retruths, replies) in 13-19 July was 406,148, 66% above the week before (244,303). At 19:00, the first full hour after the shooting (18:11 falls inside the 18:00 bar), it was 8,477, 4.2 times the June-July average for that hour. Over the week, Campaign and candidates went from 16.6% to 27.5% of the engagement, and Biden, Democrats and the left fell from 18.1% to 8.2%. Every number in the dashboard matches `Assignment20_check.sql`.

## Why this event (`DECISION_LOG.md` L-04)
- In 2024, 15-19 July are five of the six busiest days on the server (18 July: 78,224 events). The week starts with the shooting and covers the convention.
- The data can't tell the two events apart, so the dashboard names both.
- It is the one event in the data where we know the time to the minute, so the reaction can be followed hour by hour.

## How we read it (`DECISIONS.md` Q20, `DECISION_LOG.md` L-26)
- **Engagement** = the cube's Engagement measure: likes + retruths + replies (`LI`, `RET`, `REP` events), repeats counted as given (D3, D4b).
- **Dates and hours** are US Eastern (D2), the cube's Date and Time dimensions.
- **Events with an unknown date** (the date-only placeholders, L-01) drop out of every date filter. 164,349 of them are on posts created in 13-19 July. The dashboard says so.
- **The baseline** is the week before (6-12 July) for the two tables, and the weeks before 13 July on the charts.

## Files

| File | What it is |
|---|---|
| `Assignment20_dashboard.pbix` | the Power BI report, a live connection to the cube (no data and no password inside) |
| `Assignment20_dashboard.pdf` | the page exported from Power BI, for the report |
| `Assignment20_check.sql` | read-only: the numbers of every visual in plain SQL on the `_IS` tables (C1-C6) |

## The dashboard
- **Daily line chart, June-July 2024:** likes, retruths and replies per day (Date > Day, Events > Likes, Retruths, Replies), drawn as straight lines between the days (no smoothing). The title names both events. Check C1.
- **Engagement by hour, 12-14 July:** the day before, the day of the shooting and the day after, hour by hour (Time > Hour, Date > Day as legend). The title says the shooting (18:11) falls inside the 18:00 bar. Check C2.
- **Share of each day's engagement by category, 29 June - 21 July:** a 100% stacked column chart (Category as legend). Campaign and candidates is purple, Biden, Democrats and the left dark blue, Justice, FBI and conspiracy theories dark red, Election and January 6 gold, and the other categories grey. The colour key is under the title, since the legend can't show all 14 names. Assignment 21 uses the same colours. Check C4.
- **Two small tables:** engagement in 13-19 July and in the week before. Tables and not cards, because the cards round to 406K and 244K. Check C1 (sums of the days).
- **A category slicer**, saved on *All*. It filters every visual except the category chart, so you can follow one topic through the daily and hourly charts. The numbers in this README are with *All*.
- **A note** under the title with the two events and the key insights (+66%, 8,477 at 19:00, the shift between topics), the 20:00 drop and the events left out.
- No DAX: every value comes from the cube's measures, filtered by date in the visuals.

*Revised on 22 Dec (`DECISION_LOG.md` L-29), after the team's review:* straight lines, the event names in the titles, "the first full hour" for 19:00, the slicer, tables for the two totals, the shared colours and the key insights in the note. No number changed.

## Running it
1. Power BI Desktop, VPN on. Open `Assignment20_dashboard.pbix`. If it asks for the login: Analysis Services `http://131.114.50.57/olap/msmdpump.dll`, database `Group_ID_21_Cube`, Windows, *Use my current credentials*.
2. To connect a new report: Get data > SQL Server Analysis Services database, the same server and database, *Connect live*. The measures are under **Events**.
3. `Assignment20_check.sql` on the database engine (`131.114.50.57`, `Group_ID_21_DB`), C1-C6 one at a time.

## Results

Run on 16 Dec.

**The week against the weeks before (C1, C6):**

| Period | Engagement |
|---|---:|
| 29 June - 5 July | 166,407 |
| 6-12 July (week before) | 244,303 |
| 13-19 July (week of the event) | 406,148 |

The event week is 66% above the week before and 98% above the average of the two weeks before (205,355). The busiest day is 18 July (74,280), the last day of the convention. The June peaks reach about 33,000 a day (14-16 and 23-24 June).

**The first full hour after the shooting (C2, C3):**

| Hour (US Eastern) | 12 July | 13 July | 14 July | Average, June-July |
|---|---:|---:|---:|---:|
| 17:00 | 2,118 | 1,538 | 3,323 | 1,750.9 |
| 18:00 | 2,195 | 2,761 | 3,457 | 1,923.3 |
| 19:00 | 2,396 | 8,477 | 3,368 | 2,011.4 |
| 20:00 | 1,040 | 1,375 | 1,378 | 937.2 |

13 July is quiet until 17:00 (below the 12th in every hour), rises at 18:00, and reaches 8,477 at 19:00, the first full hour after the shooting, 4.2 times the average for that hour. 14 July stays above the 12th from 11:00 to 19:00.

**Which topics people engaged with (C5):** share of engagement in 29 June - 12 July against 13-19 July.

| Category | Before | Week of the event | Change (points) |
|---|---:|---:|---:|
| Campaign and candidates | 16.59% | 27.51% | +10.91 |
| Community and greetings | 26.02% | 30.41% | +4.39 |
| Justice, FBI and conspiracy theories | 7.86% | 9.18% | +1.31 |
| Media, news links and big tech | 7.57% | 8.08% | +0.51 |
| Faith, family and social issues | 7.51% | 6.43% | -1.08 |
| Foreign affairs and war | 4.40% | 2.62% | -1.78 |
| Election and January 6 | 5.21% | 2.07% | -3.15 |
| Biden, Democrats and the left | 18.12% | 8.19% | -9.94 |

The other six categories move by less than 1 point. Day by day (C4), Campaign and candidates is 26.7% on 13 July and 32.5-34.9% on 15-16 July (the first convention days). Biden, Democrats and the left falls from 14-22% a day before 13 July to 6-9% on 15-19 July.

## Notes for the report
- **The drop at 20:00 is in the data, not in the reaction.** On 53 of the 59 other days of June-July, 20:00 has less engagement than 19:00 (on average 937 against 2,011), and engagement then climbs again until 19:00. 20:00 US Eastern is 00:00 UTC, and the server's likes, retruths and replies are stored in UTC (D2). So the hours follow the UTC day of the collection. The spike at 19:00 on 13 July is real, its sudden end at 20:00 is not.
- **The reaction is bigger than shown.** 164,349 more engagement events on posts created in 13-19 July have an unknown date (L-01), 40% on top of the 406,148 in the week.
- **What the topics say:** people engaged with the campaign and the candidate, not with the election in general (Election and January 6 fell). The weeks before were dominated by Biden, Democrats and the left (the weeks after the debate of 27 June).
- **Two events in one week:** the shooting (13 July) and the convention (15-18 July) overlap, so the week's numbers can't be split between them. Only the hourly chart isolates the shooting.
- **Repeats** are counted as given, as in the cube (D4b).

## Final check

We ran `Assignment20_check.sql` on 16 Dec and compared it with the dashboard. C1 equals the daily chart (13 July: 22,798 likes, 10,942 retruths, 4,261 replies, and 18 July: 43,655, 22,225 and 8,400), and its events equal L-04 (41,803 and 78,224). C2 equals the hourly chart (8,477 at 19:00 on 13 July). C4 equals the category chart. The two tables equal the sums of C1 (406,148 and 244,303). We checked the revised page again on 22 Dec, with the slicer on *All*: every number is unchanged.
