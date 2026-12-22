# Assignment 21: Donald Trump on Truth Social, 2022 (Power BI)

**The project text:** create a plot or dashboard of your choice that provides meaningful insights into Donald Trump's activities over one or more relevant time periods.

**In short:** a one-page Power BI dashboard on Trump's posts in 2022, the year the data covers his activity. His 1,237 posts were 0.16% of all posts but got 17% of all engagement (5,895,853 likes, retruths and replies), with 3,300 likes per post against 30 for all users. Without repeated events it is still 14.6% of the engagement and about 92 times the likes per post of an average post (1,267.55 against 13.81). He posted mostly from May to September, peaking in August (389 posts), the month of the FBI search at Mar-a-Lago, when Justice, FBI and conspiracy theories became 18% of his posts. He posts more than other users at 7-8 am and 9 pm (US Eastern). Every number in the dashboard matches `Assignment21_check.sql`.

## Why 2022 (`DECISIONS.md` Q21, `DECISION_LOG.md` L-27)
- The server has events for 2022-2024 only (D6). In the warehouse Trump has 1,237 posts of 2022 and 24 of 2024, all with server events, and 35,190 archive (ARFF) posts of 2025-2026 with none (C6).
- 2022 runs from his first posts on the platform (one in February, seven in April) to October, when the post creations of the 2022 collection end. It holds the events the dashboard is about: the January 6 committee hearings (June-July) and the FBI search at Mar-a-Lago (8 August).
- 24 posts in 2024 are too few for a chart. The note on the dashboard and the results below give them in one line.

## How we read it
- **Trump** = the account `realDonaldTrump` (user_id 27, Author > Account in the cube, one user id).
- **His activity** = the posts he wrote (the cube's Posts measure with Author = Trump: counted creations, retruths included, L2) and the engagement on them (the Engagement measure: likes, retruths, replies, repeats counted, D3, D4b). Since the page compares him with all users, the two tables are also given without repeats (D4b, C10).
- **Not his activity:** the likes, retruths and replies with Trump as the acting user. The data has 1,062,790 likes by him in 2022, 90% of them repeats, on about 103,000 different posts (C7). That is how the events were generated (D4b, as in Assignment 15), not what one person did, so the dashboard leaves it out.
- **Dates and hours** are US Eastern (D2). His post times come from the post ids, so they are exact (D1). Engagement is counted by the date of the like, retruth or reply.
- **Copied counters:** none of his posts has them (C5), so all the engagement on his posts is his own.

## Files

| File | What it is |
|---|---|
| `Assignment21_dashboard.pbix` | the Power BI report, a live connection to the cube (no data and no password inside) |
| `Assignment21_dashboard.pdf` | the page exported from Power BI, for the report |
| `Assignment21_check.sql` | read-only: the numbers of every visual in plain SQL on the `_IS` tables (C1-C10) |

## The dashboard
The page is filtered to Year = 2022. Each visual has its own filter Author > Account = `realDonaldTrump`, except the tables for all users.
- **Posts and engagement by month:** columns for his posts, a line for the engagement on them (Date > Month, Events > Posts and Engagement). Check C1.
- **His posts by category and month:** a stacked column chart. Justice, FBI and conspiracy theories is dark red, Election and January 6 gold, Campaign and candidates purple, Biden, Democrats and the left dark blue, and the other categories grey (the same colours as Assignment 20). The colour key is under the title. Check C8.
- **His posts by hour:** Time > Hour. The dark bars (7:00, 8:00, 21:00) are the hours where his share of posts is above that of other users, and the title says so. Check C2.
- **Four small tables, with and without repeats (D4b):** Trump's posts, the engagement on them and his likes per post, and the likes per post on all posts, each with repeats and without them (Flags > Repeat = *First time*). The without-repeats tables are there because the page compares him with other users, as D4b asks. Tables show the full numbers, where the cards rounded them. Checks C4, C9 and C10.
- **A note** under the title with the key insights and the limits of the data (24 posts in 2024, no events for the archive posts).
- No DAX: every value comes from the cube's measures.

*Revised on 22 Dec (`DECISION_LOG.md` L-29), after the team's review:* the tables without repeats and check C10, the explanation of the dark bars, the shared colours and the key insights in the note. The numbers with repeats did not change.

## Running it
1. Power BI Desktop, VPN on. Open `Assignment21_dashboard.pbix`. If it asks for the login: Analysis Services `http://131.114.50.57/olap/msmdpump.dll`, database `Group_ID_21_Cube`, Windows, *Use my current credentials*.
2. `Assignment21_check.sql` on the database engine (`131.114.50.57`, `Group_ID_21_DB`), C1-C10 one at a time.

## Results

Run on 16 Dec.

**2022 against all users (C4, C9):**

| | Trump | All users |
|---|---:|---:|
| Posts | 1,237 | 761,250 |
| Engagement on the posts | 5,895,853 | 34,302,525 |
| Engagement per post | 4,766.25 | 45.06 |
| Likes per post | 3,300.49 | 30.14 |

His posts are 0.16% of the year's posts and get 17.2% of its engagement. In 2024: 24 posts, 67,504 engagement events (2,812.67 per post, all users 27.54), and 16,346 more on them with the unknown date (C6).

**With and without repeats (C10, run on 22 Dec):**

| 2022 | With repeats | Without repeats |
|---|---:|---:|
| Trump's posts | 1,237 | 1,237 |
| Engagement on his posts | 5,895,853 | 2,460,457 |
| His likes per post | 3,300.49 | 1,267.55 |
| All users' likes per post | 30.14 | 13.81 |
| Ratio | 109.5 | 91.8 |
| His share of all engagement | 17.19% | 14.64% |

Posts are the same in both readings, since a counted creation is never a repeat (L2). Without repeats his engagement falls by 58% and his likes per post by 62%, but he still gets about 92 times the likes of an average post. In 2024 (24 posts) the ratio is 115.1 with repeats and 74.8 without, and his share of engagement 2.11% and 1.39%.

**Month by month (C1):**

| Month | His posts | Engagement on his posts | Per post | Share of all engagement |
|---|---:|---:|---:|---:|
| February 2022 | 1 | 3,176 | 3,176.00 | 5.65% |
| March 2022 | 0 | 6,173 | - | 1.37% |
| April 2022 | 7 | 6,190 | 884.29 | 0.69% |
| May 2022 | 197 | 261,230 | 1,326.04 | 10.26% |
| June 2022 | 193 | 664,224 | 3,441.58 | 15.87% |
| July 2022 | 258 | 1,128,126 | 4,372.58 | 20.13% |
| August 2022 | 389 | 1,943,153 | 4,995.25 | 24.25% |
| September 2022 | 177 | 1,552,608 | 8,771.80 | 18.49% |
| October 2022 | 15 | 228,438 | 15,229.20 | 6.37% |
| November 2022 | 0 | 97,910 | - | 17.83% |
| December 2022 | 0 | 4,625 | - | 23.53% |

**What he posts about (C3, C8):** his posts by category in 2022 against all users' posts.

| Category | Trump | All users |
|---|---:|---:|
| Media, news links and big tech | 27.57% | 14.81% |
| Other (general comment) | 14.23% | 28.43% |
| Campaign and candidates | 11.80% | 3.41% |
| Election and January 6 | 10.59% | 3.13% |
| Justice, FBI and conspiracy theories | 10.11% | 4.61% |
| Biden, Democrats and the left | 7.28% | 6.19% |
| Reactions | 6.55% | 18.90% |
| Economy, energy and border | 5.34% | 2.35% |

The other six categories are under 3% of his posts each. By month, Justice, FBI and conspiracy theories is 7, 15 and 11 of his posts in May, June and July, then 70 of 389 in August (18.0%) and 21 of 177 in September. Election and January 6 has its largest months in June and July (37 and 42 posts).

**When he posts (C2):** share of his 2022 posts against all users' posts, by hour (US Eastern).

| Hours | Trump | All users |
|---|---:|---:|
| 0:00-6:59 | 5.66% | 10.12% |
| 7:00-8:59 | 14.06% | 6.87% |
| 10:00-11:59 | 7.60% | 16.41% |
| 21:00-21:59 | 7.68% | 4.42% |
| 22:00-23:59 | 9.37% | 14.03% |

## Notes for the report
- **Reach far beyond his share of posts:** 0.16% of the posts, 17% of the engagement (about 15% without repeats), about 110 times the likes of an average post (about 92 times without repeats, C10). His share of all engagement grows every month from May to August (10% to 24%).
- **His topics follow the news:** Justice and FBI jumps in August, after the FBI search at Mar-a-Lago on 8 August. Election and January 6 peaks in June and July, the months of the House January 6 committee hearings. These are matches in time, read from the categories of Assignment 2, not a measure of cause.
- **A daily rhythm of his own:** he posts early (7-8 am) and in the evening (9 pm), and less than others in late morning and late at night. Post times are exact, so this pattern is real, unlike the hours of likes in Assignment 20.
- **Engagement per post is by the date of the reaction:** after his posts stop in October, the likes on his earlier posts keep coming (97,910 in November), so October's 15,229 per post includes engagement on September's posts.
- **The limits:** post creations end in October 2022, 2024 has 24 of his posts, his archive posts of 2025-2026 have no events, and his reactions as a user are left out (C7).

## Final check

We ran `Assignment21_check.sql` on 16 Dec and compared it with the dashboard. C1 equals the monthly chart (May: 197 posts and 261,230 engagement, August: 389 and 1,943,153). C2 equals the hourly chart (76 at 7:00, 98 at 8:00, 95 at 21:00). C8 equals the category chart (70 Justice posts in August). The two tables equal C4 and C9 (1,237 posts, 5,895,853 engagement, 3,300.49 and 30.14 likes per post). On 22 Dec we added C10 and the two tables without repeats, and they match it (2,460,457 engagement, 1,267.55 and 13.81 likes per post).
