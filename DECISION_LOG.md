# Decision log

A dated record of every decision we take or change, with **why** and **where in the course it comes from**. `DECISIONS.md` holds the rules as they stand now. This file keeps the history behind them, so we can always trace a rule back to the evidence and the course material.

**Course sources cited**
- **DSS I book:** *Decision Support Databases Essentials* (Module I): section 2.1 (conceptual model: fact types, dimensional attributes, hierarchies), section 3.4 (project quality control: logical design rules), Appendix B.4 (Inventory case study: averages over periods).
- **LDS guide:** the Laboratory of Data Science study guide (Module II, lessons 1-24): Part 9 (ETL transformations), Part 10 (surrogate keys), Part 11 (SSAS: unknown member, hierarchies, attribute relationships).
- **Project text:** `lds_project-2627-november.pdf` and the November clarification sheet.

Earlier decisions (17-25 Nov) are dated in the header of `DECISIONS.md`. From 28 Nov every change is logged here.

---

## 28 Nov 2026: After the team's review of Assignments 1-7

Two teammates reviewed Assignments 1-7. Every point is tracked in the Docs tracker *Teammates' review of A1-A7*. The decisions below change data, so they lead to **schema v6** and a full reload (Assignments 4, 5, 7). L-07 to L-10 come from step 1 of the to-do list: checking Assignments 8-21 against v6 (two passes). They were settled before reloading, so nothing has to be redone twice.

### L-01: Placeholder dates point to the unknown date (-1), in both copies
- **Rule (changes D1):**
  - A like, retruth or reply stamped at exact midnight (`00:00:00.000`), at the end-of-day value (`23:59:59.999`) or at the sample's cap (`2026-09-20 13:59:59.999`) has an unknown date and an unknown hour.
  - Its `date_key` and `time_key` are -1, and `date_usable = 0`.
  - The event stays in every count. Creation events are not affected: they take their post's time.
- **Evidence (checked 28 Nov):**
  - Sample event 35579087 is `2024-07-07 23:59:59.999` in `subsample_events.xml` and `2024-07-08 00:00:00.000` on the server. SQL Server's `datetime` rounds `.999` up to the next day.
  - 729,843 of the server's 729,844 midnight events fall on their post's creation day.
  - In the sample, all 1,462 end-of-day events are dated the day before their post (Assignment 1, events cleaning 1.6).
  - So the date is a stand-in derived from the post, not the day the event happened.
  - Server check before the v6 fact load (`Assignment7_precheck.sql` C7, 1 Dec): no like, retruth or reply at the sample's cap (`2026-09-20 14:00:00.000` as stored), so the exact-midnight rule covers every placeholder on the server. 4 events fall in the last 10 ms of a day (`23:59:59.990` or later). The end-of-day value `.999` cannot be stored there (it rounds to the next midnight), and about 4.4 such events are expected by chance among 38.4 million timestamps, so they are real times and keep their date.
- **Why:**
  - The facts are transaction facts. Their date dimension is the date the event occurred. Here that date is unknown.
  - The course rule for an unknown dimension value is the "Not Found" member, not a guessed value.
  - Before this decision, `_python` kept the placeholder date with `date_usable = 0`, while `_IS` treated the midnight date as usable. Now both copies follow one rule.
- **Course source:**
  - DSS I book 2.1, *fact types*: a transaction fact's dimension is the *event date*.
  - DSS I book 3.4, *logical design*, rule 2: *"when a fact record is missing a dimension data, the foreign key value is the surrogate key of the record 'Not Found'"*.
  - LDS guide 11.3: the -1 rows are ordinary "Unknown" members in the cube.
- **Effect:**
  - About 17% of the 2024 server events leave the date-based results.
  - Assignments 9, 15, 17, 18 and 20 count only events with a known date. Assignment 15 shows the unknown month separately or leaves it out, and says so.
  - The busiest day changes (L-04).
- **Implementation note (found in step 6, 28 Nov):**
  - Assignment 1's `midnight` test looked only at `00:00:00` and ignored the milliseconds. So it also caught 8 sample likes, retruths and replies with real milliseconds in the first second after midnight (`00:00:00.251`, `00:00:00.073`...).
  - Since November these had wrongly lost their hour.
  - The test now requires exactly midnight: no fraction, or only zeros, as on the server (`00:00:00.000`).
  - In the sample, every exact-midnight event is a creation (426), so `date_usable = 0` stays at 1,742 and 8 more events keep their hour.
- **Changes:** D1; **Assignment 1 events cleaning** (its rule table and `DATE_NOT_USABLE` also cover a non-creation event at exact midnight, plus one sentence on the server's rounding; re-run, since its rules are the ones Assignment 7 applies); Assignment 4 (date key -1 when `date_usable = 0`); the Derived Column of `Load_Facts.dtsx`; `Assignment7_check_facts.sql`.

### L-02: Media measures stay 0; a status flag `media_known` tells unknown from none
- **Rule (changes W8):**
  - `media_count`, `media_kb` and `media_kb_first_use` on the fact stay NOT NULL, with 0 by default.
  - A new fact column `media_known` (bit) is 1 when the post has media data: the truths posts of the 2022 scrape.
  - Assignment 16 averages the yearly storage over the years with media data, and the grand total sums them.
- **Evidence:** media data exist for 2022 posts only. 2023, 2024 and ARFF posts have NULL media on `DIM_POST` but 0 on the fact rows, so an average over every year would count them as "no media".
- **Why:**
  - The course rule is no NULL measures, with 0 as the default.
  - The difference between unknown and none is a status of the post. That belongs in a status indicator, which is a degenerate dimension on the fact.
  - The average must divide by the periods it covers.
- **Course source:**
  - DSS I book 3.4, *logical design*, rule 2: *"The default value for all the fact measures must be zero in the schema"*.
  - DSS I book 3.4, rule 3: *degenerate dimensions*, status indicators in the fact table.
  - DSS I book Appendix B.4: average = sum / number of periods, not the SQL AVG over rows.
- **Changes:** W8; schema v6 (both fact tables); Assignment 4; Assignment 5 column list; `Load_Facts.dtsx`; the check scripts; the cube (a "Media known" attribute).

### L-03: `part_of_day` nests inside `day_night`
- **Rule (changes W10):**
  - `day_night` stays as it is: night 20:00-07:59, day 08:00-19:59.
  - `part_of_day` becomes Morning 08-11, Afternoon 12-15, Evening 16-19, Night 20-07.
  - Hour -> part of day -> day/night is then one hierarchy.
- **Evidence:** before this change, `part_of_day` used 6-hour blocks (Night 00-05, Morning 06-11, Afternoon 12-17, Evening 18-23). So 21:00 was "Night" in one attribute and "Evening" in the other (raised by a teammate).
- **Why:**
  - Two attributes of one dimension must not give one word two meanings.
  - Bands that roll up into each other give a natural hierarchy with an attribute relationship, which SSAS uses for aggregations.
  - Assignment 8 defines night as 20:00-07:59, so that is the band to keep.
- **Course source:**
  - DSS I book 2.1, *Step 4*: time periods follow the logic of the event analysed.
  - DSS I book 2.1, *Step 5*, and DSS I book 3.4, 4(d), on hierarchies and readable attribute values.
  - LDS guide 11.2, *attribute relationships*.
- **Changes:** W10; Assignment 4 (`dim_time.csv`); both `DIM_TIME` tables (reloaded with the rest).

### L-04: The busiest day: correct the claim, frame Assignment 20 on the week of 13-19 July 2024
- **Rule:** the "busiest day" is measured on events with a known date (L-01). Assignment 20 shows the reaction in the week of 13-19 July 2024: the shooting on 13 July, followed by the Republican National Convention (15-18 July).
- **Evidence (28 Nov, on the v5 tables, so UTC dates with the placeholders counted):**
  - On the whole server, the ten busiest days are 5-15 September 2022 (top: 14 Sep 2022, 394,439 events).
  - In 2024, 15-19 July holds five of the seven busiest days (18 Jul 78,514; 16 Jul 77,944 events with a real date).
  - 60% of the events dated 14 July 2024 were placeholders.
- **Confirmed on the v6 warehouse (1 Dec, US Eastern dates, known dates only; `Assignment7_assumption_checks.sql` C9, C10):**
  - The 15 busiest days are all 1-15 September 2022. The busiest is 14 Sep 2022 with 394,680 events.
  - In 2024, 15-19 July are five of the six busiest days: 18 Jul 78,224; 16 Jul 74,352; 15 Jul 67,304; 19 Jul 64,625 (22 Jul 60,028 and 17 Jul 59,294 follow).
  - The week of Assignment 20, day by day: 13 Jul 41,803; 14 Jul 48,348; 15 Jul 67,304; 16 Jul 74,352; 17 Jul 59,294; 18 Jul 78,224; 19 Jul 64,625. Activity rises after the shooting and peaks on 18 July, the last night of the convention, so the choice of week holds.
- **Why:** the earlier claim ("14 July 2024, 76,902 events, the busiest day on the server") was wrong. The week also covers the convention, which the data cannot separate from the shooting, so the dashboard names both.
- **Course source:** project text, Assignment 20 (*"behavior in reaction to a specific, relevant event"*).
- **Changes:** the Assignment 3 README, the `DECISIONS.md` note for Assignment 20, finding F12 of the report draft.

### L-05: Smaller code changes made in the same reload
- **Assignment 5:**
  - Check that every CSV row has as many fields as its table has columns (`zip` silently ignored a difference).
  - Count `author_user_key = -1` in the final check.
  - Say "v6" where the notebook still says v4.
- **Assignments 4 and 5:** print paths relative to the repository, not the full `C:\Users\...` path.
- **Assignment 6:** not affected by the reload. Re-run on 2 Dec only so that it prints a relative path, like Assignments 4 and 5 (same 1,972,879 events and shares).
- **`Load_Facts.dtsx`:** `StartFrom` back to 0.
- **Why:** the teammates' points 10, 11, 12, 15 and 16. They are cheap now, because these notebooks run again anyway.
- **Course source:** LDS guide 6, *checklist before running on the full project data* (row counts, foreign keys, read-back).

### L-06: Text corrections (no data change)
- **Changes:**
  - Assignment 1 README: merge sections 4 and 5, drop "provisional", and state repeats and dominant posts as in D4a/D4b.
  - Assignment 2 README: the human check measures plausibility (agreement), not accuracy; add one line on its limits.
  - Assignment 3 README: the right number of foreign keys (24, 12 per copy, under v5; 26, 13 per copy, since v6 added `DIM_FLAGS`).
  - Assignment 6 README: call it a systematic 1-in-20 sample, not "representative".
- **Why:** the teammates' points 1-4, 6 and 14.
- **Already done on 28 Nov:** L3, L4 and L6 now match the saved SSIS packages (the cast in the source query, the "Check constraints" box, commit sizes, lookup behaviour).

### L-07: The warehouse clock is US Eastern time (date and hour keys)
- **Rule (changes D2):**
  - `date_key` and `time_key`, in both copies, are the date and hour in US Eastern time (`America/New_York`, with daylight saving), not UTC.
  - `event_time` on the fact keeps the UTC time the keys are derived from, for tracing: for a creation, the post-id time; for any other event, the time as stored on the server. This is what both copies already store.
  - `DIM_POST.created_at` stays in UTC (from the post id). Its `created_date_key` and `created_time_key` are in Eastern time.
- **Evidence (step 1 of the to-do list, 28 Nov):**
  - With UTC keys, the night band 20:00-07:59 is 16:00-04:00 in New York in summer (15:00-03:00 in winter). Assignment 8's "night" would count US afternoons and evenings.
  - Post creations peak at 15-20 UTC, which is 11:00-16:00 in New York.
  - The 13 July 2024 shooting happened at 18:11 New York time (22:11 UTC), so that evening's reactions were split over two UTC dates.
  - The 2022 source itself stored creation times in US Eastern time (Assignment 1).
- **Why:**
  - Truth Social is a US platform, and the assignments ask about human behaviour: night and day (8), reactions to an event (20), Trump's activity (21). Night must be the users' night.
  - One clock for every key, as before. Only the zone changes.
- **Assumption to state in the report:**
  - US users span several time zones. Eastern is the platform's home zone and the zone of the 2022 source.
  - For likes, retruths and replies the zone of the server's timestamps cannot be told: we read them as UTC, as before, then convert. Their hours were flat anyway (D1).
  - Creation times are exact, because they come from the post id.
- **How:**
  - **Assignment 4:** `zoneinfo` converts each UTC time to `America/New_York`.
  - **SSIS, likes, retruths and replies:** the source query converts with `AT TIME ZONE 'UTC' AT TIME ZONE 'Eastern Standard Time'`. SSIS expressions have no time-zone function, so this joins the documented SQL exception (L3).
  - **SSIS, creation events:** they take `created_date_key` and `created_time_key` from `DIM_POST` with the existing Lookup, so no conversion is needed there.
  - **Placeholders:** they are recognised on the raw server timestamp, before conversion (L-01).
- **Course source:**
  - DSS I book 2.1, *Step 4*: time periods follow the logic of the event analysed.
  - DSS I book 3.4, 4: dimensions must be defined once and shared (one clock for both copies).
- **Changes:** D2; Assignment 4 (date and hour keys of facts and posts); the source query and Derived Column of `Load_Facts.dtsx`; the check scripts. The busiest days and the night-day figures are redone after the reload.

### L-08: Unique keys for quarters and seasons in `DIM_DATE`
- **Rule (adds to W10):**
  - `DIM_DATE` gets `quarter_key` (YYYYQ, e.g. 20243) and `season_key` (season year × 10 + season number: winter 1, spring 2, summer 3, autumn 4; e.g. 20243 = summer 2024).
  - The unknown row (-1) gets -1 for both.
- **Why:**
  - The cube's quarter and season levels need a key that is unique across years, and an order. With `quarter` (1-4) or `season` (a name) alone, the cube would merge every year's Q3 or summer into one member.
  - A single integer key is simpler than a composite key and sorts correctly.
- **Course source:**
  - DSS I book 2.2 (surrogate key YYYYMMDD for dates; month as YYYYMM) and Appendix B.4 (*"a value of the attribute Quarter is an integer of the form YYYYQ"*).
  - LDS guide 11.2, *key column pitfall*.
- **Changes:** W10; schema v6 (`DIM_DATE` in both copies); Assignment 4.

### L-09: A junk dimension for the event flags (`DIM_FLAGS`)
- **Rule (new W17):**
  - A small dimension `DIM_FLAGS` holds every combination of four status flags of an event: `is_repeat`, `dominant_post`, `post_created` and `media_known`. That makes 16 rows, each with a readable label for each flag (for example "Repeat" / "First time").
  - The fact gets `flags_key` = `is_repeat` + 2 × `dominant_post` + 4 × `post_created` + 8 × `media_known`, so no Lookup is needed.
  - The four flag columns stay on the fact for the SSIS queries of Assignments 8-13.
- **Evidence (second pass of step 1, 28 Nov):**
  - The cube must slice by these flags: Assignment 16 needs `media_known`. D4b needs user results with and without repeats. D4a needs the dominant posts.
  - A dimension built straight from the fact table would have one member per event: 39.5 million members.
- **Why:**
  - Several small status indicators belong together in one junk dimension with one row per combination. That keeps the cube small.
  - Readable labels instead of 0/1 codes.
- **Course source:**
  - DSS I book 3.4, *logical design*, rule 3 (degenerate dimensions: a junk dimension *"is preferable in the presence of several attributes of state indicators"*).
  - DSS I book 3.4, 4(d): attribute values that read as words, not 0/1 codes.
- **Changes:** W17 (new); schema v6 (`DIM_FLAGS` and `FACT_EVENTS.flags_key` in both copies); Assignment 4 (`dim_flags.csv`, `flags_key`); Assignment 5 (one more table); `Load_Dimensions.dtsx` (one more data flow); the Derived Column of `Load_Facts.dtsx`; the check scripts.

### L-10: Users who share a username are linked as one account
- **Rule (extends W5):**
  - When several user ids carry exactly the same username, `same_account_as` on each of them points to the lowest of those ids, as W5 already does for the four twin accounts.
  - The ids stay separate.
  - Assignment 15 and the cube can then count per account: `same_account_as` if set, else the user's own id.
  - Usernames that differ only in letter case stay separate, as before.
- **Evidence (28 Nov):**
  - 78 usernames are carried by more than one user id (57 by two, the rest by 3 to 8 ids).
  - Together they hold 204 ids, so 126 ids get a `same_account_as` (each name keeps its lowest id unlinked).
  - The cross-file notebook of Assignment 1 (1.12) counts 75 names under 214 ids in the raw `users.xml`. The difference is expected: one of those groups is the placeholder `-1` (18 ids, a missing username, NULL after cleaning), and the four twin names appear only after cleaning, which adds each missing twin author (74 + 4 = 78 names, 196 + 8 = 204 ids; checked on `users_clean.csv`, 29 Nov).
  - Apart from the 4 known twins, they are unprofiled users with consecutive ids in the 2024 range (for example `TiaLou83` under 8 ids, `alliechi` under 8). That looks like one account given a new id each time the 2024 scrape met it, not different people.
- **Why:**
  - Assignment 15 counts events per account, so one account must not be split over several rows.
  - Linking keeps every id and every event (flag, don't delete).
- **Course source:**
  - LDS guide 9.1 (ETL transformations: *resolve inconsistencies, record linkage, merge-purge*).
  - DSS I book 3.1 (*cleaning: the name of the town can be written in different ways*).
- **Changes:** W5; Assignment 4 (`dim_user.csv`); the cube (an "account" attribute from a named calculation in the data source view).

### Considered and not changed
- **Outdated comments in the v5 SQL:** the v3 and v4 lines are a deliberate change log.
- **Re-running Assignment 4 for verification:** it was already run with every input file and reproduced by a teammate. It runs again anyway in the v6 reload.
- **Python 3.12 versus the course's "below 3.12":** left as it is (team decision). We checked that the code compiles under 3.11.
- **A follows table for follower-network queries (Assignments 12, 13, 19):** not added. Each user's list is capped at 50 and 992 users have none, so it would be weak evidence. Assignment 12 uses `follower_count` on `DIM_USER`.
- **Empty usernames (19 users):** left empty in the tables. The cube shows them through a named calculation (the username, or "user" plus the id), so no table changes.
- **A post dimension in the cube:** still left out (W16). Every query the cube answers uses the fact's own keys.
- **Hours in the cube's date dimension:** date and hour stay separate dimensions. Assignment 20 crosses them.

## 2 Dec 2026: Assignment 8

### L-11: How the night-day score is reported
- **Rule (extends Q8):**
  - Night is 20:00-07:59 on the US Eastern hour keys, read from `DIM_TIME.day_night`.
  - Likes also get a score without repeated likes (`like_score_norep`), as D4b asks for results that compare users.
  - Scores are rounded to 4 decimals, half up (`DT_NUMERIC(18,4)`).
  - Every user id is kept, also with one post. Ids that share a username are not merged.
  - The report reads the post scores from 10 posts on.
- **Evidence (2 Dec, `Assignment8_check.sql`):**
  - Over the 18,672 users who post, the median post score is 0: over half have no night post, mostly because they posted once or twice. From 10 posts on (3,760 users) it is 0.535, from 50 on (1,751) 0.543, close to the overall 0.564.
  - Only 6 usernames in the result have more than one id (14 rows), none of them with posts.
  - The first run wrote 17 digits and values such as `4.577E-4`.
- **Why:**
  - The question asks for a score per user, so the package keeps every user and the reading threshold sits in the report, where it is stated.
  - Merging ids (as Q15 does per account) would change nothing measurable here.
  - Four decimals are enough to compare users and make the CSV readable.
- **Course source:**
  - Project text, Assignment 8 (the score per user) and Assignment 7 (*the smaller fact table is suggested for verifying results manually*).
  - LDS guide Part 9 (ETL transformations in SSIS: Lookup, Derived Column, Aggregate).
- **Changes:** Q8; `Assignment 08/` (the packages' Scores column, `Assignment8_check.sql` N5, README).

### Considered and not changed
- **A filter on the number of posts inside the package:** left out, see L-11.
- **Saving the SSIS password:** the projects keep no password in the repository. Visual Studio runs a package from its saved files, so each teammate saves the password locally (protection level *EncryptSensitiveWithUserKey*) and clears it before committing (Assignment 7 and 8 READMEs).

## 3 Dec 2026: Assignment 9

### L-12: How the cumulative likes per post are computed
- **Rule (extends Q9):**
  - For category c and month m: likes (`LI` events on c's posts) from the first month up to m, divided by c's posts (`post_created = 1`, retruths included) from the first month up to m.
  - The month is the event's month on the US Eastern calendar (L-07). Likes with an unknown date are left out and counted (`Assignment9_check.sql` C1).
  - Months: every month with a like or a post in some category. A category's rows start in its first active month; a later month without activity repeats the cumulative figures with 0 in the month.
  - Ratio rounded to 4 decimals (as L-11), empty when the category has no post yet.
  - `RET` events are not posts: "reposted ones" are the retruth posts, which are posts with their own creation.
- **Evidence (3 Dec, the sample computed from `dw_csv`):**
  - 783 rows, 14 categories, 56 months; 457,984 likes with a known date (1,039 left out) and 2,418 posts, the same 881 + 1,537 posts as Assignment 8 on this copy.
  - 5 sample rows have likes before the category's first post, and 6 months have no activity inside a category's range: both cases occur, so the rule for them is needed.
  - We compared the package's steps and the window-function query of the check script with a direct running total on 200-300 random cases: identical.
  - **Run on the full table (3 Dec):** 462 rows (14 categories × 33 months), equal row by row to the window-function query (C2b). The October 2024 figures add up to the 24,920,225 likes with a known date and the 890,277 posts (C1, C2a). The spot check on `date_key` alone (C3) agrees. The sample's file equals the Python result.
- **Why:**
  - Likes and posts over the same months give a ratio that reads as "likes per post so far". The other readings of "total number of posts" are computed in C5 for the report.
  - A row for every month after the start keeps the series continuous, as "each month" asks, without inventing rows before a category exists.
  - SSIS has no window function and no cross join: a Merge Join on a constant key pairs every month with every earlier monthly row, and an Aggregate sums them. That is the self-join running total, done on the few hundred monthly rows, so the blocking Sorts cost nothing.
- **Course source:**
  - Project text, Assignment 9.
  - DSS I, lesson 16 (running totals with analytic functions, and reports without them); DSS I book 5.4-5.5.
  - LDS guide 9.3 and exercise 9.4 (Merge Join needs sorted inputs; a customer × month grid built with Merge Join). Part 9 (Lookup, Derived Column, Aggregate, Multicast).
- **Changes:** Q9; `Assignment 09/` (the SSIS project, `Assignment9_check.sql`, README).

### L-13: The comparison leaves out every retruth with copied counters, not only the dominant posts
- **Rule (changes D4a):**
  - Main results keep every event, as before.
  - The comparison that D4a gave "without the dominant posts" now leaves out every post with `has_copied_counters = 1`: the retruths that carry their original's counters. The dominant posts are among them.
  - Assignment 9 shows it at the last month (`Assignment9_check.sql` C6). Assignments 10 and 11 give their second result this way, for all posts and for the posts that repost Trump.
- **Evidence (3 Dec, A9 check C6 on the full table, and `dw_csv`):**
  - On the server, 5,756 retruths with copied counters (0.65% of the posts, all from the 2022 scrape) hold 6,632,190 of the 24,920,225 likes with a known date: 26.6%.
  - Their share differs a lot by category: No text 94.9%, Election 37.8%, Reactions 32.1%, Justice 28.7%, against 8.9-10.0% for Faith, COVID and Culture. Without them, No text falls from 252.9 to 19.0 likes per post and Reactions from 11.09 to 7.56. The other categories keep almost the same order.
  - The eight dominant retruth rows hold 250,720 of these likes: alone they explain little of the effect (Reactions 9.4 without them).
  - Only 75 of the 5,963 retruths with copied counters in the warehouse have their original in the data, so the likes are rarely counted twice. What they distort is the likes per post: one repost carries the whole popularity of a post that is otherwise missing.
- **Why:**
  - The events are the given data and every later result (cube, MDX, dashboards) counts them, so the main result keeps them: flag, don't delete.
  - A comparison exists to show how much a doubtful part of the data moves a result. The doubtful part is every copied counter, not the nine largest. The nine hold only 3.8% of the copied likes (250,720 of 6,632,190), so leaving out only them would hide the rest.
  - One comparison instead of two keeps each result readable: the dominant posts are a subset of the new one.
- **Course source:**
  - LDS guide 9.1 (ETL data quality: flag doubtful data, keep it, and handle it in the analysis).
  - DSS I book 3.4, rule 3 (status indicators on the fact, here `has_copied_counters` and `dominant_post`, used to filter results).
  - Project text, Assignment 7 (the instructors' events are the data for Assignments 7-21) and the project check of 24 Nov (such choices are ours to state as assumptions).
- **Changes:** D4a, Q9, Q10, Q11; `Assignment9_check.sql` C4b, C6; the Assignment 9, Assignment 1 and `cleaned` READMEs; the report's Assumptions paragraph.

### Considered and not changed
- **`has_copied_counters` in `DIM_FLAGS` and on the fact, for the cube:** not added. It would change the schema and need a full reload. The SSIS queries (Assignments 9-11) read the flag from `DIM_POST` with a Lookup, and the MDX queries (15-18) count events and likes per account, year, season and category, not likes per post, so the cube does not need it. Where copied counters can still move an MDX result (Assignment 18 compares the seasons of 2023 with those of 2022, which hold every copied like), the report says so. If a dashboard needs it, the data source view can add it as a named calculation from `DIM_POST`.
- **The 207 ARFF retruths with copied counters:** they have no events on the server, so they change no result.

## 3 Dec 2026: Assignment 10

### L-14: How each category's average likes are compared with the other categories
- **Rule (extends Q10):**
  - avg(c) = likes of c / posts of c. Likes are the `LI` events on c's posts, of every date and repeats included. Posts are `post_created = 1`, retruths included (L2). A post with no like counts with 0.
  - avg(others) = the likes of all the other categories added up / their posts added up (pooled). ratio(c) = avg(c) / avg(others), computed from the counts.
  - Every date counts: the question has no time, so the 425,001 likes with an unknown date (L-01) are in, unlike Assignment 9's months.
  - The unknown category (-1) is left out: it has no post and no like.
  - One file holds both results: the main columns with every event, the `_nc` columns without the posts with `has_copied_counters = 1` (L-13).
  - Averages and ratio rounded to 4 decimals, half up (L-11). Empty if a denominator is 0.
- **Evidence (3 Dec, the sample computed from `dw_csv`; Assignment 9's results):**
  - The sample gives 14 rows, 459,023 likes and 2,418 posts; without copied counters 195,371 likes and 2,399 posts. The package's steps (emulated) and the plain SQL of `Assignment10_check.sql` C2 (run in SQLite) both give the Python result exactly.
  - Pooled and unpooled readings differ a lot when categories differ in size: on the server the posts per category run from 4,421 (No text) to 222,444 (Other). On the sample, Election's ratio is 0.46 pooled and 0.47 as the mean of the other averages, but Reactions' is 4.79 against 2.77 and No text's 6.29 against 10.25.
  - **Run on the full table (3 Dec):** 14 rows with all 25,345,226 likes and 890,277 posts (C1, C2a), equal row by row to the plain-SQL query (C2b) and to the spot check (C3). The sample's file equals the Python result.
  - Ratios: Election 2.13, Media 1.69, Justice 1.60 ... Culture 0.53, Reactions 0.35; No text 9.26, but 0.93 without the retruths with copied counters, which carry 94.8% of its likes. Without them the other 13 categories change places only between neighbours.
  - C4: as the mean of the other averages, every ratio falls (Media 0.94, because No text's 253 likes per post weighs as one of 13); known dates only moves No text to 9.41 and the others by less than 0.08. No like falls on a post without a creation on the server.
  - A side effect of pooling, stated in the README: a large category is compared with the others without itself, so Media (13.5% of the posts) ranks above Justice and Community above Other although their averages are nearly equal.
- **Why:**
  - "Average likes in the category" is an average per post: likes / posts. Leaving out the posts with no like would compare the liked posts only and hide how often a category goes unnoticed.
  - The pooled average of the others is the average likes of a post outside the category. The mean of the 13 other averages would give a category of 4,421 posts the weight of one of 222,444. An average over a group is the sum over the number of units (DSS I, Appendix B.4). C4 gives it for the report.
  - The question has no time dimension, so no like is left out for lack of a date. C4 shows the known-date reading beside it.
  - Both results in one file keep the comparison of L-13 side by side, as the report shows it.
  - In SSIS, "all the other categories" is the total minus the category: an Aggregate without group-by gives the totals, and a Merge Join on a constant key puts them on every category row (the Assignment 9 construct). No subquery and no SQL logic beyond the source's column list.
- **Course source:**
  - Project text, Assignment 10.
  - DSS I book, Appendix B.4 (averages over a group: sum / number of units); DSS I lesson 16 (`SUM(...) OVER ()` for a share of a total, used in the check script).
  - LDS guide Part 9 (Lookup, Derived Column, Aggregate, Multicast) and 9.3 (Merge Join needs sorted inputs).
- **Changes:** Q10; `Assignment 10/` (the SSIS project, `Assignment10_check.sql`, README); the root README.

### Considered and not changed
- **The mean of the other categories' averages as the result:** kept as a reading in `Assignment10_check.sql` C4 (`b_mean_of_others`), see the Why above.
- **Leaving out repeated likes or the likes on posts whose creation is not on the server:** the main result counts the events as given (D3, D4b), as Assignments 8 and 9. C4 gives both readings, so the report can say how much they move the ratio (without repeats No text falls to 5.71 and Election to 1.74; on the server no like falls on a post without its creation).

## 4 Dec 2026: Assignment 11

### L-15: Trending and flopping: the reposts of Trump include quotes; four files
- **Rule (extends Q11):**
  - Per author: mean and population sd of likes over all their posts (`post_created = 1`, likes = `LI` events, 0 included). Trending: likes ≥ mean + sd; flopping: likes ≤ mean - sd; neither when sd = 0. Per author and category: `trending_pct` = 100 × trending / posts, `trending_factor` = (T - F) / (T + F), 0 when T + F = 0.
  - **A repost of Trump** is a post by another user that retruths one of his own posts (`reposts_trump`) or quotes one of his own posts (not one of his retruths). Trump is `user_id` 27, as in Assignment 4. In the Trump file each post is measured against its author's normal over all their posts.
  - Four files per copy: every post, the reposts of Trump, and both without the retruths with copied counters (L-13). Without them, they count neither as posts nor in the author's normal.
  - Mean and sd rounded to 4 decimals (L-11). The trending and flopping tests are done exactly in whole numbers (d = n*x - S ≥ 0 and d² ≥ n*Q - S²).
  - As D4b asks of results that compare users, the totals and the per-category shares are also computed without repeated likes (`Assignment11_without_repeats.sql`). **Run 5 Dec:** trending 57,990 to 65,745 and flopping 9,257 to 13,806 without repeats. The first six categories keep their places, the others move by one or two; the Trump file 49 trending and 451 flopping instead of 45 and 260.
- **Evidence (4 Dec):**
  - Diandra's package of 3 Dec gives, on the sample, exactly the result of an independent Python computation from `dw_csv` (1,774 rows: posts, trending, flopping, mean and sd). On the full table it gave 54,061 rows, 18,672 authors, 890,277 posts, 57,990 trending and 9,257 flopping posts.
  - Its Trump file (retruths only) gave 32,813 posts with 1 trending and 260 flopping. A retruth is not liked itself (L-13): only 1 of the 32,923 retruths of Trump in the warehouse has any like. So the file measured only that retruths get no likes.
  - The warehouse holds 685 posts by other users that quote one of Trump's own posts (716 quotes of him in all, 31 by Trump himself). Quotes are the user's own posts: 72% of the quotes of Trump have likes, 184 on average (`like_count`), and none is also a retruth of him.
  - The whole-number test agrees with the floating-point test on 260,000 random cases. The check script's `AVG`/`STDEVP` reading, run in SQLite on the sample, gives the same four files as Python.
  - **Run on the full table (4 Dec):** all eight files equal the plain-SQL recomputation (C2b) row by row, apart from one mean of exactly 1.35875 that SQL's floating-point `ROUND` gives as 1.3587. The sample's files equal the Python result. Every post: 54,061 rows, 57,990 trending, 9,257 flopping, as Diandra's run. Trump file: 33,498 posts (32,813 retruths, 685 quotes), 45 trending (44 quotes), 260 flopping (all retruths); the retruths of Trump have 0 likes but one (C4), the quotes 36.2 on average against 29.6 for other posts.
  - Without copied counters, trending rises from 57,990 to 71,677: a retruth with copied counters inflates its author's sd (the user with the most posts: 44.5 with them, 1.3 without), so 281 users get a different normal.
- **Why:**
  - "Posts that reposted content from Donald Trump": a quote reposts his content with the user's comment, as a retruth does without one. Retruths alone cannot answer a question about likes, because they carry none of their own.
  - Measuring against the author's normal over all their posts is what "the user's average" says. The Trump file restricts the posts counted, not the normal.
  - The four files keep the comparison of L-13 beside the main result, as Assignments 9 and 10 do.
- **Course source:**
  - Project text, Assignment 11 (the definitions, "document the edge cases in the report", the separate file).
  - DSS I book, Appendix B.4 (averages over the units); LDS guide Part 9 (Lookup with ignore failure, Aggregate, Derived Column) and 9.3 (Merge Join on sorted inputs).
- **Changes:** Q11; `Assignment 11/` (rebuilt SSIS project, `Assignment11_check.sql` with Diandra's checks N1-N5 and her spot check folded into C1-C5, README, expected sample files); the root README.

### Considered and not changed
- **Trump's own posts in the Trump file:** left out, as `reposts_trump` leaves out his own retruths: the file is about other users reposting him.
- **A sample sd (n - 1):** kept the population sd that Q11 set on 17 Nov: the posts are all of the user's posts, not a sample of them.
- **Trending only for posts above a minimum of likes:** not added. The definition is relative to each user, and the report gives the share of users for whom flopping is impossible (C3).

## 5 Dec 2026: The per-category results on confident labels

### L-16: Assignments 9-11 are also computed without the low-confidence labels
- **Rule (carries out the C7 rule of Assignment 7):**
  - Every per-category result of Assignments 9, 10 and 11 is recomputed without the posts whose category label has `category_confidence = 'low'`, beside the result on all posts, with each category's rank in both readings (`Assignment 11/Assignment11_confident_labels.sql`, C1-C4).
  - Kept: labels of high or medium confidence, and the labels with no confidence at all (Reactions, Other, No text), which are definitions rather than guesses (Assignment 2).
  - The main results stay on all posts. The report gives one line on whether the leading categories hold.
- **Evidence (5 Dec, `dw_csv`):**
  - Low-confidence labels: 40,387 of the 929,591 posts in the warehouse (4.3%), all in topics 1-11, from 0.9% of Community to 15.9% of Foreign affairs.
  - High alone (145,138 posts, 15.6%) would drop most of each topic and every post of Reactions, Other and No text, so it could not compare the 14 categories (the C7 note: high alone is too small).
  - The script's all-posts columns, run in SQLite on the sample, give exactly Assignment 10's and Assignment 11's sample results.
  - **Run on the full table (5 Dec):** 39,036 of the 890,277 posts on the server have a low-confidence label (4.4%; Foreign affairs 16.1%, Justice 13.9%, Election 13.0% ... Community 0.9%). The all-posts columns equal the published results (Assignment 9's October 2024 ratios, Assignment 10's `ratio`, Assignment 11's per-category shares).
  - **The leading categories hold.** Assignment 9 and Assignment 10: the same rank for all 14 categories; no value moves by more than 1.0 like per post (Economy 38.6 to 39.6) or 0.06 in the ratio (Economy 1.38 to 1.43, Media 1.69 to 1.75), apart from No text, 9.26 to 9.44: its own posts are all kept, but the other categories lose their low-confidence posts. Assignment 11: three pairs of neighbours swap places (Justice and Community, Economy and Culture, Foreign affairs and Other); no share moves by more than 0.3 points. Without the copied counters as well, the order matches Assignment 10's but for one swap of neighbours (No text and Foreign affairs).
- **Why:**
  - The categories are model and rule labels (Assignment 2: 66% fit in the human check), so a per-category result should show it does not rest on the doubtful labels.
  - Leaving out only the low-confidence labels removes the doubtful posts without changing what a category is.
  - In Assignment 11 each author's normal stays over all their posts: a label changes the category a post counts in, not its likes.
- **Course source:** Assignment 7 assumption check C7 and its rule in `DECISIONS.md` (notes for the report); LDS guide 9.1 (flag doubtful data, keep it, and show its effect).
- **Changes:** `Assignment 11/Assignment11_confident_labels.sql` and README; the report draft.

## 5 Dec 2026: Assignment 12

### L-17: Assignment 12: the accounts with a million followers, their reach and how concentrated their audience is
- **Rule (Q12):**
  - The query: for every account with `follower_count` ≥ 1,000,000, its reach (posts, likes, likes per post, likes per post per 1,000 followers, also without the retruths with copied counters) and the concentration of its audience (distinct likers, likes per liker, the share of the top 10 likers, the share of repeated likes, the top-10 share without repeats). A second file names each account's top 10 likers.
  - Posts and likes as in Assignments 9-11 (`post_created = 1`; `LI` events, every date, repeats counted). The audience columns use only likes by a known user. Every account above the cut is listed, also without posts (dimension rows without facts, clarification sheet).
  - The top 10 is found with native components: per account, a histogram of the likers by number of likes, a Merge Join of the histogram with itself, and an Aggregate of the likers above each value. A liker's rank is 1 + the likers with more likes, so ties share a rank.
- **Evidence (5 Dec, `dw_csv` and the A11 result files):**
  - `DIM_USER` has a follower count for the 21,955 profiled users (median 1,929). 2,079 have 10,000 or more, 155 have 100,000 or more, **12 have a million or more**. 11 of the 12 have posts on the server (`truthsocial` only one); `FoxNews` has none.
  - The 12 split into people (Trump, Donald Jr., Eric Trump, Scavino: 900-3,300 likes per post on the server) and media brands (NewsMax, Hannity, Bongino, BabylonBee, D'Souza: 220-390 likes per post, with many more posts).
  - Repeats are concentrated: 20 users hold 62% of all repeated events (Assignment 7, C5), so a big account's likes may come from a small core.
  - On the sample, the Python result, a step-by-step emulation of the histogram method and the check script's window functions (`ROW_NUMBER`, `RANK`, run in SQLite) agree on every row of both files.
  - **Run on the full table (5 Dec):** both files equal `Assignment12_check.sql` (C2a sums: 8,599 posts, 6,969,024 likes, 5,922,779 known likes, 236,709 likers, 2,226,525 top-10 likes, 3,952,677 repeated likes; C2b, C3 rows). The sample's files equal the Python result. People (Trump, his sons, Scavino) get 0.63-1.07 likes per post per 1,000 followers, media brands 0.15-0.34. On every account the 10 most active likers give 36-44% of the known likes, and they are the same users (C4: Alan0354 and a1java in the top 10 of all 11 accounts with posts; TUBA1956, UltraMAGA2020, karaleigh729 and the `realDonaldTrump` account in 10). Each of them likes 71-98% of an account's posts (D'Souza's 55-58%; `truthsocial`'s single post, 100%), each many times. Without repeats, ranked by distinct posts liked (a top 10 of its own), the top 10's share falls to 1.2-8.4%. *(Wording corrected 6 Dec: it said 90-98% and "their share".)* By follower band (C5) the top-10 share is 38-44% everywhere, while repeats grow with the followers (47% to 67%).
  - So the concentration is a property of how the events were generated (F1: repeats fall on a small pool of heavy users), and the report gives both readings: with repeats, a few users dominate; counting each user once per post, the audiences are broad.
- **Why:**
  - "One or a few accounts with many followers": a million is a round cut that keeps the few largest accounts (12), and C5 of the check script gives the same measures by follower band from 100,000, for context.
  - Followers are the potential audience. Likes per post per 1,000 followers and the audience concentration show who actually reacts and how broadly. It also uses the user dimension in both roles (author and liker).
  - Assignment 13 (Leslie) looks at how engagement is spread over the posts. Assignment 12 looks at how it is spread over the users who give it, for the largest accounts. The two answer different questions.
- **Course source:** project text, Assignment 12; LDS guide Part 9 (Lookup, Conditional Split, Aggregate, Derived Column) and 9.3 (Merge Join on sorted inputs, also as a left join); DSS I book, section 2.1 (a dimension used in two roles).
- **Changes:** Q12; `Assignment 12/` (SSIS project, `Assignment12_check.sql`, README, expected sample files); the root README.

### Considered and not changed
- **A Script Component with a counter to rank the likers:** not used. The course asks for native components, and the histogram self-join gives the same top 10 exactly.
- **Engagement per month:** left out of this query; the monthly view belongs to the cube (Assignments 15 and 21).
- **Likes by the unknown user in the audience columns:** left out, since user -1 is not one person. They still count in `likes`.

## 5 Dec 2026: Diandra's re-run of Assignments 9-11

### L-18: Text corrections from Diandra's review and a folder-by-folder check, no result changes
- **What happened:** Diandra re-ran Assignments 9, 10 and 11 (both packages each) on her laptop: all 12 files equal the ones on GitHub, every row and column, and the numbers in the files match the READMEs. She raised three small points.
- **1. D4a called the eight dominant retruth rows "reposts of Trump".** They copy Trump's first post, but that post is not in the truths file, so their `original_post_id` is empty and `reposts_trump` = 0 (`DIM_POST`, checked 5 Dec on `dw_csv`: all eight). That is why they are not in Assignment 11's Trump file (her check N5). The flag follows its rule (a retruth whose original is resolved and written by Trump, Assignment 4), so the sentence is corrected, not the flag.
- **2. Two decimals in Assignment 10 were rounded twice.** The README tables rounded the file's 4-decimal values again: Media's average 44.0850 became 44.09, Justice's ratio 1.6050 became 1.61 and Culture's 0.5350 became 0.54. The exact values are 44.08496, 1.60499 and 0.53497, so 44.08, 1.60 and 0.53. Corrected wherever quoted (Assignment 10 README, L-14, the progress notes, the report draft). The C5 spread table already said 44.08. A scan of every 4-decimal value in the Assignment 9, 10 and 12 result files that ends in 50 found no other figure quoted this way (Assignment 11's shares are computed from the counts).
- **3. The file connections keep the default output path** (`C:\Users\hajar\...`) as their saved value. That is the last value of the `OutputFolder` expression, which Visual Studio writes into each file connection when it saves. It is evaluated again at every run, so it is never used. Removing it would come back at the next save, so it stays, and the root README explains it.
- **4. Folder-by-folder review of the same evening** (every README, notebook, check script and SSIS project against the results and the decisions; no result changes, nothing to re-run):
  - Four Assignment 1 notebooks had markdown notes written before L-13 and L-15 (the second result "without the dominant posts", the Trump file "with the 32,923 retruths", the night-day score "close to 1 for every user"). Each now carries a dated update note. The code and outputs are untouched, so no re-run.
  - D4b's list of results also given without repeats now includes Q12 (Assignment 12 has the top-10 share without repeats), here and in the Assignment 1 README.
  - Assignment 8 README: the last two columns of the table by number of posts are over the users with a score (the users who post only at night have none); the headers now say so.
  - Assignment 11 README: a note that the eight dominant retruth rows are not in the Trump file, and why (point 1).
  - `cleaned/README.md`: the four files of the human check (`hand_check_human_50_done.csv` and the three readers' files) added to the list of files in the repository.
  - Root README: the cube (Assignment 14) belongs to Part 1, not Part 2.
  - Checked and unchanged: the key figures of Assignments 8-12 recomputed from their result files equal the READMEs; every relative link resolves. Every notebook ran in order without errors and holds no personal path. Every committed SSIS project and package is *DontSaveSensitive* and its only SQL is the source's column list.
- **Course source:** project text (results must be documented accurately); LDS guide Part 9 (expressions on connection managers).
- **Changes:** D4a, D4b; the Assignment 1, 8, 10 and 11 READMEs and four Assignment 1 notebooks (markdown only); `cleaned/README.md`; L-14; the root README (Tools); the progress notes and the report draft.

## 5 Dec 2026: Assignment 13

### L-19: Assignment 13: engagement concentration over the posts, on the server's events
- **Rule (Q13):**
  - Leslie's question and design are kept: is engagement concentrated in a small share of the posts? Likes, retruths, replies and their sum; the share held by the top 1, 5, 10, 25, 50 and 100% of the posts; a second reading without the retruths with copied counters.
  - What changes:
    - The source is the fact table: a post's likes, retruths and replies are its `LI`, `RET` and `REP` events (every date, repeats counted), over the posts with their counted creation (`post_created = 1`).
    - Each measure is ranked on its own.
    - Three more readings: without repeats (D4b), the 2022 scrape and the 2024 scrape.
  - The top K is found with native components, as in Q12 (a histogram of the posts per value, joined with itself). The result is a CSV for each copy.
- **Evidence (5 Dec, Leslie's first version and `dw_csv`):**
  - Her package read `like_count`, `retruth_count` and `reply_count` from `DIM_POST_IS` (929,582 posts with counters). Recomputed on `dw_csv` it gives exactly her figures: the top 1% hold 52.70%, the top 5% 98.35% (53.28% and 98.53% without copied counters).
  - But the 35,181 ARFF posts in those counters (median engagement 14,458; truths posts: 1) are 3.8% of the posts and hold 94.2% of the engagement, and 29,621 of the 46,480 posts in the top 5%. The ARFF posts have no events on the server (D6), and their counters are not compressed (F2, W3), so the first reading mostly measured the gap between the two sources.
  - On the truths posts alone, the same counters give 60.5% for the top 1% and 88.3% for the top 5%. By scrape they differ: the top 1% hold 61% in 2022 and 28% in 2024.
  - Her package also ranked with a C# Script Component, computed the shares in SQL scripts, and wrote its result into a new table, `OLE_DST_POST_ENGAGEMENT`, in the group database. Its package and project stored an encrypted password (*EncryptSensitiveWithUserKey*) and targeted SQL Server 2025.
  - On the sample, the Python result, a step-by-step emulation of the histogram method and `Assignment13_check.sql` (window functions, run in SQLite) agree on all 120 rows; C3 of the check script reproduces the first version's figures and the ARFF share.
  - **Run on the full table (5 Dec):** `concentration_IS.csv` equals `Assignment13_check.sql` C2b on all 120 rows (C2a sums 1,326,182,596 and 27,162,932). The sample's file equals the Python result. C3 gives the first version's 52.70%, 98.35% and the ARFF share 94.23% (29,621 posts). The top 1% of the 890,277 posts hold 58.56% of the engagement, the top 5% 86.38%, the top 10% 94.30%; 370,215 posts (41.6%, all of the 2022 scrape) have none. Without the retruths with copied counters 51.17% and 83.31%; without repeats 44.41% and 78.30%; 2022 scrape 61.21% and 90.17%, 2024 scrape 31.70% and 54.93% (no 2024 post without a like and a reply). 18 of the 20 posts with the most engagement are retruths with copied counters (C4).
- **Why:**
  - The clarification sheet says Assignments 7-21 use only the server's events. Likes are the `LI` events, and the counters stay for comparison only (D3). Counters of different sources are never mixed (W3).
  - Ranking each measure on its own gives the share of that measure held by its own top posts, which is what "concentrated" asks. It also does not depend on how ties are broken.
  - The readings follow the rules of Assignments 8-12: without copied counters (L-13) and without repeats (D4b). The two scrapes are on different scales (F15).
  - Native components, a CSV, the shared `DW.conmgr` and *DontSaveSensitive* keep A13 consistent with A8-A12 and with the minimal-SQL rule. A result table in the warehouse would add a table outside schema v6.
- **Course source:** project text, Assignment 13 and the clarification sheet; LDS guide Part 9 (Aggregate, Union All, Multicast, Derived Column) and 9.3 (Merge Join on sorted inputs); DSS I book, Appendix B.4 (shares of a total over the units).
- **Changes:** Q13; `Assignment 13/` (SSIS project, `Assignment13_check.sql`, README, expected sample file); the root README. On the server: the first version's table `OLE_DST_POST_ENGAGEMENT` was dropped on 5 Dec, so the group database holds only the schema v6 tables again.

### Considered and not changed
- **Ranking by total engagement and reporting the likes, retruths and replies of those posts** (the first version's table): not kept. Ranking each measure on its own answers "how concentrated is each measure"; the engagement rows already rank the posts by their total.
- **A Gini coefficient:** not added. The six thresholds read more directly and match the first version.

## 6 Dec 2026: Assignment 14

### L-20: The datacube: Diandra's project, reviewed against the course slides and the queries of Part 2
- **Rule (Q14):**
  - One cube, `TruthSocial` (Analysis Services database `Group_ID_21_Cube`), on `FACT_EVENTS_IS` and its six dimension tables, `_IS` only (D6, clarification sheet).
  - Built by Diandra as a Visual Studio Analysis Services project (`Assignment 14/Assignment14_SSAS/`, solution `Group_ID_21_Cube.slnx`), deployed and processed on 6 Dec. Reviewed on 6-7 Dec and redeployed on 7 Dec (the review fixes are listed below).
  - Dimensions and hierarchies:
    - Date, type Time. Calendar: Year -> Quarter -> Month -> Day. Seasons: Season Year -> Season -> Day. Months, quarters and seasons are keyed on the unique `month_key`, `quarter_key` and `season_key` (L-08).
    - Time. Day part: Day Night -> Part Of Day -> Hour (L-03).
    - User, role-playing as Actor and Author (W4). Attributes User, Account (account = `same_account_as` if set, else the user id; W5, L-10) and Is Profiled.
    - Category (with Category Kind), Event Type, Flags (the junk dimension, W17).
  - No post dimension (W16). The -1 rows are ordinary *Unknown* members (W11).
  - Measures (measure group Events): Events (count of rows), Posts (sum of `post_created`), Media Count, Media KB (each use) and Media KB First Use (each file once) (W8).
  - Calculated measures (MDX script): Creations, Likes, Retruths, Replies (`Events` of that type, D3), Engagement, Likes per Post, Media GB and Media GB First Use (KB / 1024²).
  - Labels, sort keys, the account key and the 0/1 number of `post_created` are named calculations in the data source view, not new columns in the warehouse.
  - The data source uses the SQL login and "Use the service account". The repository keeps `DW.ds` without the password (`PasswordRemoved`).
- **Review fixes (6-7 Dec), each checked on the project files:**
  - The database ID and name changed from `Assignment14_SSAS` to `Group_ID_21_Cube`: the course's set-up step changes the ID in the `.database` file, and names carry the group's account (slides lds.09, 5).
  - Account showed numbers: it now has a name column (`account_name`, the account's username).
  - *Unknown* members showed "-1 Q0", "Unknown -1", 1900-01-01 or -1: every date label now gives "Unknown" for the -1 row (`quarter_label`, `month_label`, `season_label`, and the new `date_label`, `year_label`, `season_year_label`).
  - Part Of Day and Day Night were keyed on their names, so they sorted alphabetically (Afternoon, Evening, Morning, Night): they are now keyed on `part_of_day_key` (1-4) and `day_night_key` (1-2), in time order, and keep their names.
  - The date attributes had the types Days, Months, Quarters, Years: now Regular, as slide 9 advises; the dimension keeps type Time (slide 8).
  - The measure group is named Events. The Posts measure and the calculated measures were added (slides 13 and 36: calculated members).
- **Evidence:**
  - Diandra's first deployment (6 Dec, `Assignment14_check.mdx` C1-C3) equals every earlier result: 39,457,587 events (25,345,226 likes, 9,763,673 retruths, 3,313,991 replies, 1,034,697 creation events), 890,277 counted post creations, 4,137,965 likes on Trump's posts (Assignment 12).
  - Every hierarchy is natural on the data (6 Dec, `dw_csv`, whose dimension rows are the `_IS` rows): the 1,691 days fall into 57 months, each in exactly one quarter (20) and one season (21); each season lies in one season year; each part of the day in one of day or night.
  - The 487,297 user rows form 487,171 accounts, and the username is the same within every account (L-10 links ids only on the same username), so the account's name is well defined.
  - A validator read the reviewed project back: every file parses, every table, column, key, relationship, attribute, hierarchy level and MDX reference exists.
  - The media figures of W8 use 1 GB = 1024² KB, so Media GB does too.
  - The redeployment (7 Dec) gives the same numbers in the cube and in SQL for all ten checks C1-C10 (`Assignment14_check.mdx` against `Assignment14_check.sql`): the totals above, 57 category-year cells, 182 season-category cells of likes, the top 10 accounts of September 2022, the parts of the day and the member counts (1,691 days, 25 hours, 487,297 users in 487,171 accounts). Detail in `Assignment 14/README.md`.
- **Why:**
  - The project text asks for the hierarchies and the measures the queries need: events by acting account and month (A15); media by creation year, with *Media* = known (A16); events by category and year (A17); likes by category and season against the season a year before (A18).
  - Unique, ordered keys give one member per month, quarter and season, sorted in time; attribute relationships along the hierarchies let Analysis Services reuse lower-level aggregations.
  - Defining the calculated measures once, in the cube, gives every query and dashboard the same definition of a like or of engagement (lesson 20, metrics).
  - Readable member names (accounts, "Unknown", parts of the day in order) make the query results readable without a lookup.
- **Course source:** project text, Assignment 14 and the introduction ("document the datacube creation process"); slides lds.09 (SSAS: naming 5, deployment 6, data source and impersonation 7, dimension and attribute types 8-9, build, deploy and process 10-11, calculated members 13 and 36); LDS guide Part 11 (11.1 data source, DSV and named calculations; 11.2 attribute relationships and natural hierarchies; 11.3 unknown member). DSS I book 2.1 (hierarchies; a dimension in two roles) and 3.4 (junk dimension).
- **Changes:** Q14; `Assignment 14/` (the SSAS project, `Assignment14_check.mdx`, `Assignment14_check.sql`, README); the root README; `.gitignore` (`*.dwproj.user`).

### Considered and not changed
- **An XMLA script instead of the project:** a script version (create and process) was drafted on 6 Dec before Diandra's project was known. We dropped it: her project is deployed, matches every result, and Visual Studio is the course's tool (slides lds.09). Its check scripts were merged into hers (C4-C10).
- **A distinct count of active users and a follower band:** not added now. No Part 1 result needs them. If the Part 2 queries or dashboards (A19-A21) do, a distinct count goes in its own measure group (it is not additive).
- **Time-intelligence members in the cube** (previous year, previous season): left to the queries of Assignments 17 and 18. The *Unknown* year (key -1) sorts before 2022, so a generic "previous year" member would compare 2022 with the unknown dates; the queries exclude it explicitly.
- **`has_copied_counters` in the cube:** still left out (L-13). The MDX queries count events and likes, not likes per post.
- **Build warnings** ("create hierarchies" on Category, Flags and User; "avoid visible attribute hierarchies" on Date and Time): left. They are best-practice hints. The queries use the attributes directly.
- **The provider:** .NET SqlClient, as the project refused the newest OLE DB driver; it affects processing time only.
- **Aggregation design:** none for now. The cube is small enough for MOLAP without designed aggregations. If the Part 2 queries are slow, the wizard can add them without changing any result.
- **Sorting the *Unknown* members last, or the categories by key** (review of 7 Dec): not changed. Moving *Unknown* after 2026 would let `PrevMember` and `ParallelPeriod` skip it, but it means new member keys and a redeploy for what one filter in the A17 and A18 queries does. The categories sort by name, and a query or dashboard that needs the order of Assignments 9-11 orders by the key. Nothing in Assignments 15-21 needs a new table or view in the warehouse, so Part 2 needs no change to the database.

## 9 Dec 2026: Diandra's evaluation of Part 1

### L-21: Presentation fixes from the evaluation, and the contents of the zip
- **What happened:** Diandra evaluated Part 1 as an examiner would (`LDS_Group21_Part1_Evaluation.pdf`, 9 Dec): complete and technically sound, no correctness issue, every result verified. The weaknesses are in presentation (long READMEs, some elaborate solutions). She listed ten changes.
- **Already done:** the A12 and A13 wording (pushed 7 Dec, L-17, L-19); the reason for the systematic sample next to its check (Assignment 6 README); the state of the database (16 tables of schema v6, checked by her on 8 Dec).
- **Done now (text only, no result changes):**
  - The root README opens with one index: each assignment's main file and its result in one line (it replaces the Progress table and the *Where to start* list).
  - Every assignment README opens with an *In short* line, the question and the answer, before the method; each figure in it was checked against the README's own body.
  - Assignment 2: a paragraph on the two broad categories. *Media, news links and big tech* and *Other (general comment)* hold 38.3% of all posts, 38.5% of the server's posts and 37.6% of the server's events (41.0% of the 2022 events, 10.6% of the 2024 ones; Assignment 14, check C6); what each holds, why neither is split, and that every per-category result lists them as rows of their own.
  - Assignment 7: the four build guides are labelled supporting material (not moved, as other files link to them by name).
  - Assignment 12: the simpler ranking (a Sort and a Script Component numbering the rows) is named, with why the histogram self-join was kept (native components, ties share a rank).
  - `CHANGES_after_Part1.md`: the file the rules ask for, for any change to the Part 1 code after it is handed in, with its format.
- **The zip:** `LDS_project_Group_ID_21.zip`. It leaves out every data file: the original dataset (as the project asks) and the derived data (`cleaned/` but its README, `categories.csv` and the hand-check files; `dw_csv`, `json_download`), which the notebooks rebuild. About 40 MB, mostly the results of Assignments 8 and 11. Also left out: `bin`, `obj`, `.vs`, the `.user` files and `.git`.
- **Not done:** resetting the saved output path in the SSIS file connections (her item 8, low priority): it needs re-saving and re-running every package, the value returns at the next save, and it is never used (L-18, point 3). Her advice for the report and the oral (the data flow of each assignment in one line, why each Merge Join or Lookup, a map from hierarchies to queries, the cube screenshots, a 10-page selection) goes into Part 2.
- **Course source:** project text (delivery: one zip, without the original dataset; later changes to Part 1 in a dedicated file).
- **Changes:** the root README; the READMEs of Assignments 1-14 and of `cleaned/`; `CHANGES_after_Part1.md` (new).

## 9 Dec 2026: Assignments 15-18

### L-22: The first MDX queries: Diandra's 16-18 checked, 15 built
- **Rule (Q15-Q18):** each query has an MDX file, a read-only SQL check on the `_IS` tables and a README. The results are equal in both.
  - **A15** (built 9 Dec): for each month, the total over all accounts (Actor = *All*), then every account with events, largest first (`Generate` over the months, `Order` within each). Account as in Q15 (`same_account_as` if set, else the user id; the unknown user is one row, *Unknown*). The 729,844 events with an unknown date are left out of the months and shown apart in check Q3. Q2 gives the same without repeats (D4b).
  - **A16-A18** (Diandra, 8 Dec): A16 averages the media storage over the years in which posts with known media were created (`Posts > 0`, not `NonEmpty`: likes dated 2023 on 2022 posts count as 0, not empty), every use in Q1 and each file once in Q2. A17 compares each year with `PrevMember` and leaves 2022 empty, as its previous member is the Unknown year. A18 compares each season with `ParallelPeriod` on the Seasons hierarchy; the 2022 seasons have no comparison.
- **Evidence (9 Dec):**
  - A15: Q1 has 844,318 rows (844,285 account-month pairs + 33 totals) = SQL C3; Q3 = SQL C1 on all 35 rows. Q4 = SQL C2 (and Assignment 14's C8). In every month the accounts add up to the total. The totals add up to 38,727,743, with the 729,844 of unknown date the 39,457,587 of the fact table. Year totals 35,064,112 / 202,295 / 3,461,336 = Assignment 14's C5.
  - A16-A18, checked against the cube checks of Assignment 14 (C4, C6, C7, equal to SQL on 7 Dec): A16's totals are C4's (75,713,536 and 54,338,864 KB). A17's 42 changes recomputed from C6, from -99.91% to -95.21% in 2023 and +803.98% to +2,268.79% in 2024, and the category shares in its notes (Campaign 6.9% -> 31.3%, Media 22.3% -> 7.9%). A18's 46 pairs, eight seasonal averages and largest increases recomputed from C7.
- **Changes:** Q15-Q18; `Assignment 15/` (new); the A16 README (the 302 posts with media but no creation event, 0.27 GB not in the cube); the A15-A18 READMEs aligned with those of A1-A14 (title marked *(MDX)*, an *In short* line, the rule and log entry next to *How we read it*); the root README (index rows 15-18).

## 10 Dec 2026: Final run of every check

### L-23: Every check run again on the final database
- **What happened:** on 10 Dec we ran every check once more on the final `_IS` and `_python` tables and on the processed cube: the SQL scripts of Assignments 3 (`check_schema`, `inventory`, `server_checks`, `timestamp_peaks`), 7 (`precheck`, `check_dimensions`, `check_facts`, `assumption_checks`), 8 (`check`, `spot_check`), 9, 10, 11 (`check`, `without_repeats`, `confident_labels`) and 12-18, and the MDX of Assignments 14 (C1-C10), 15 (Q3, Q4), 16, 17 and 18. Not rerun: `Assignment3_sample_vs_server.sql` (neither the sample nor the server's events have changed) and the full Q1 and Q2 of Assignment 15 (about 844,000 rows each, compared in full on 9 Dec; C3 still gives their row count).
- **Evidence:** we compared every number with the README of its assignment and with this log. None differed. Among them: 39,457,587 events with unique ids; 16 tables with the row counts of schema v6; every `_IS` dimension equal to its `_python` twin; 0 broken rules and 9 trusted constraints on `FACT_EVENTS_IS`; 890,277 posts created; media 72.21 / 51.82 GB; the results of Assignments 8-13 to the last digit; the MDX of 14-18 equal to their SQL checks cell by cell (A14 C6 and C7, A15 Q3 on 35 rows, A17's 42 rows, A18's 46 rows).
- **Also found:** `Assignment 15/Assignment15_check.sql` was missing from the working folder (not deleted in git). We restored it from the last commit, unchanged, before running it.
- **Changes:** a *Final check* section at the end of the READMEs of Assignments 1-18 (in Assignment 1, section 5; Sources becomes 6); one line under the index of the root README. No code and no result changed.

## 12 Dec 2026: Plainer wording

### L-24: The READMEs, notebook notes and comments rewritten in plainer language
- **What happened:** we went through every Assignment folder (1-18) and the root files and rewrote the text in plainer, shorter language, as we'd explain it to each other: the READMEs, the markdown cells and code comments of the notebooks, the comments of the SQL and MDX scripts, and the Assignment 7 build guides.
- **What didn't change:** no code, query, SSIS package, cube file or result. In the notebooks only markdown cells and comments changed (code, outputs and execution counts are as they were), and in the scripts only comment lines changed. Both were checked against the last commit, and every number in the edited text is the same as before.
- **Also corrected:**
  - Assignment 2 now says that all three of us did the human check of 50 labels: Diandra and Selina read the posts blind, and Leslie read them as the third reader, starting from Diandra's file. The settled figures don't change (66% fit, 84% fit or arguable). The same in `DECISIONS.md` and `cleaned/README.md`.
  - Two stale lines on where the hand-check files are kept (root README, `cleaned/README.md`) now point to `cleaned/`.
  - The expected value in one comment of `Assignment7_precheck.sql` (C7) now gives the 4 real end-of-day events found on 1 Dec, as in D1.
  - Part 4 of Assignment 2 again says that the check of the rejected alternative for the low-confidence labels was an AI-assisted reading of 30 posts.
  - Deadline dates removed from the READMEs and the log. The changes file is now `CHANGES_after_Part1.md`, with no date in its name.
  - The folders of Assignments 1-9 are now `Assignment 01` to `Assignment 09`, so GitHub lists 1-18 in order. Every link and path follows, and so does the saved output folder of Assignments 8 and 9 (`Project.params` and the file connections), plus two print labels in the Assignment 4 and 5 notebooks and their outputs.
  - Assignment 12 now names both exceptions to the 71-98% range: D'Souza (55-58%) and `truthsocial`, whose single post all ten top likers liked (Leslie's review, 14 Dec).
  - Plain typing everywhere outside code and outputs: dashes, minus signs, ellipses, middle dots and curly quotes are plain characters, arrows outside the data-flow diagrams are `->`, and two clauses joined by a semicolon are two sentences.
- **Changes:** the files above, text only. Part 1 isn't handed in yet, so nothing goes in `CHANGES_after_Part1.md`.

## 14 Dec 2026: Assignment 19

### L-25: Our own MDX query: engagement against share of posts (Leslie's question, rebuilt)
- **Rule (Q19):** per known year and category, the share of the year's posts, the share of the year's engagement, and the engagement index (one over the other). Posts = the cube's `Posts` measure, engagement = its `Engagement` measure, year = the year of the event. The year totals include the Unknown category, as the *All* member does. Q2 gives the same without repeats, Q3 the totals, Q4 the indexes of 2022-2024 side by side. The SQL check gives the same (C1-C4) and two readings for the report that the cube can't give: without the retruths with copied counters (C5, L-13) and by the year the post was created (C6, W16).
- **Where it comes from:** Leslie proposed the question and a first version: engagement events divided by `CR` events, per year and category, with its SQL check. We reviewed it together on 14 Dec and kept the question. What we changed, and why:
  - The denominator is the `Posts` measure (890,277), not the `CR` events (1,034,697): those also count the 144,420 repeated creations of merged post ids (L2).
  - Engagement per post can't be compared across years: it falls in 2023 and 2024 mostly because less was collected (Assignment 17). Within one year both shares come from the same collection, so the index compares the categories fairly, and 1 is that year's average.
  - The year is the event's date for both engagement and posts. A like given in 2023 on a 2022 post counts in 2023 (as in Assignment 16), so C6 gives the reading by the post's creation year.
  - No text's high value is mostly the copied counters (94.8% of its likes, L-14), so C5 shows it without them.
- **Evidence (14 Dec, the sample):** the sample events of `dw_csv` loaded into SQLite. C1, C2, C5 and C6 equal a separate Python computation of the definitions (70 rows each, every value), C3's years add up to all the sample's posts and engagement, and C4 equals C1's 2022 and 2024 indexes. **Run on the server (14 Dec):** Q1 = C1 and Q2 = C2 on all 42 rows, Q4 = C4 on all 14, Q3 = C3 on all 5; Q3 matches Assignment 14's C4 and C5 (890,277 posts, 38,422,890 engagement events), and C6's years add up to the same 38,422,890.
  - 2022: Election 2.20, Campaign 2.03, Justice 1.79, Media 1.52 ... Community 0.50, Culture 0.49, Reactions 0.36; No text 13.02, but 1.14 without the copied counters (C5).
  - 2024: Community and greetings 1.69, Media 1.44, Election 1.17; Campaign and candidates 0.97 with 32.17% of the posts; Reactions 0.58, Culture 0.55.
  - Without repeats (Q2) and by creation year (C6), 2022 and 2024 keep the same picture. 2023 does not (Community 2.14 by the like's date, 1.08 by the post's), so the report compares 2022 with 2024.
  - Of the 144,420 repeated creations, 142,856 are dated 2024 (Q3: events - engagement - posts), so the first version's 2024 values were cut almost in half.
- **Course source:** project text, Assignment 19 (a non-trivial query, justified analytically); the MDX lessons (a tuple with the *All* member for a share of a total, `Generate`, `Order`, `NonEmpty`); DSS I lesson 16 (`SUM(...) OVER (PARTITION BY ...)` for shares, used in the check).
- **Changes:** `Assignment 19/` (query, check, README); `DECISIONS.md` Q19; the root README (index row 19).

## 16 Dec 2026: Assignments 20 and 21

### L-26: The dashboard on the reaction to 13 July 2024
- **Rule (Q20):** one Power BI page, a live connection to the cube (`Group_ID_21_Cube`), no DAX. A daily line chart of likes, retruths and replies (June-July 2024), engagement by hour on 12-14 July, each category's share of each day's engagement (29 June - 21 July), two cards (13-19 July and the week before), and a note with the two events, the 20:00 drop and the events left out. `Assignment20_check.sql` gives every visual's numbers in plain SQL (C1-C4, C6) plus the category shares before and during the week for the report (C5).
- **Where it comes from:** Leslie built a first version on 15 Dec: Power BI connected to the warehouse, the week of 13-19 July, cards, a daily chart, a doughnut of the three event types, engagement by category, and a map of places mentioned in post text (`text_places.csv`, joined to `DIM_POST_IS`). We rebuilt it on 16 Dec, keeping her week and her cards:
  - A baseline: one week on its own can't show a reaction, so the charts start before 13 July and the cards compare with the week before.
  - The hour: the shooting has a known time, so engagement by hour on 12-14 July shows the immediate reaction.
  - The categories as shares of each day, so the shift between topics shows, not just which topics are large.
  - No map: the places come from a file outside the warehouse, describe what posts mention rather than where anyone is, and say nothing about the reaction. Her README already noted that its cross-filtering was not checked.
  - Both events named, as L-04 decided; the cube's measures instead of report measures, so the numbers match A14-A19.
- **Evidence (16 Dec, `Assignment20_check.sql` on the server and the exported page):**
  - C1 equals the daily chart: 13 July 22,798 likes, 10,942 retruths, 4,261 replies (41,803 events with the creations, as L-04); 18 July 43,655, 22,225 and 8,400 (78,224 events). Engagement 406,148 in 13-19 July, 244,303 in 6-12 July (+66%), 166,407 in 29 June - 5 July.
  - C2 equals the hourly chart: 13 July is below 12 July in every hour until 17:00, then 2,761 at 18:00 and 8,477 at 19:00.
  - C3: over the other 59 days of June-July, 19:00 averages 2,011 and 20:00 937; 20:00 is below 19:00 on 53 of them. 20:00 US Eastern is 00:00 UTC, so the drop comes from how the events were stored (UTC days, D2), not from behaviour.
  - C4 equals the category chart; C5: Campaign and candidates 16.59% -> 27.51% of the engagement, Community and greetings 26.02% -> 30.41%, Election and January 6 5.21% -> 2.07%, Biden, Democrats and the left 18.12% -> 8.19%.
  - C6: 164,349 engagement events on posts created in 13-19 July have the unknown date (729,844 in all), so the week's reaction is larger than shown.
- **Course source:** project text, Assignment 20; lesson 24 (Power BI: a live connection to SSAS uses the cube's measures and hierarchies; slicers and cross-filtering); LDS guide 9.1 (state what is left out).
- **Changes:** `Assignment 20/` (report, PDF, check, README); `DECISIONS.md` Q20 (Q21 keeps the rest of the old Q20-21 row); the root README (index row 20, folder tree).

### Considered and not changed (Assignment 20)
- **A geographic dimension in the cube** (Leslie, 15 Dec): not added. No event has a location, places mentioned in post text say nothing about where anyone is, and adding a dimension would change the schema, the load and the cube on the day the database locks.
- **A marker line at 13 July on the daily chart:** Power BI draws such lines only on a numeric or date axis, and the cube's Day is a text label, so the note names the dates instead.

### L-27: The dashboard on Donald Trump's activity: his posts of 2022
- **Rule (Q21):** one Power BI page, a live connection to the cube, no DAX, filtered to 2022. Posts and engagement on his posts by month, his posts by category and month, his posts by hour, two small tables (his posts, the engagement on them and likes per post; likes per post on all posts), and a note. Tables instead of cards, because the cards rounded the numbers (1K for 1,237) and the new Card visual offers no way to switch it off. `Assignment21_check.sql` gives every visual's numbers in plain SQL (C1-C4, C8, C9) and the limits of the data (C5-C7).
- **Why 2022 and why only his posts:**
  - The server has his 1,237 posts of 2022 and 24 of 2024, all with events; his 35,190 ARFF posts (2025-2026) have none (C6). So 2022 is the period where his activity can be followed; 2024 is one line in the note.
  - The events with Trump as the acting user (1,062,790 likes, 401,491 retruths and 136,302 replies in 2022) are 90% repeats, on about 103,000 different posts for the likes (C7). They come from how the events were generated (D4b; he is the second most active account of September 2022 in Assignment 15), not from what he did, so they are left out.
- **Evidence (16 Dec, `Assignment21_check.sql` on the server and the exported page):**
  - C4, C9: 1,237 posts of 761,250 (0.16%) with 5,895,853 of 34,302,525 engagement events (17.2%); 4,766.25 engagement per post against 45.06, 3,300.49 likes per post against 30.14.
  - C1: posts by month 1, 0, 7, 197, 193, 258, 389, 177, 15 (February-October); his share of all engagement 10.3% in May, 24.3% in August.
  - C8: Justice, FBI and conspiracy theories 7, 15 and 11 posts in May-July, 70 of 389 in August (the FBI search at Mar-a-Lago, 8 August), 21 in September; Election and January 6 largest in June and July (37, 42), the months of the January 6 committee hearings.
  - C2: 14.1% of his posts at 7-8 am against 6.9% of all posts, 7.7% at 9 pm against 4.4%; 5.7% at night (0-6) against 10.1%.
  - C5: none of his posts has copied counters. C6: 16,346 engagement events on his 2024 posts have the unknown date.
  - Every visual equals its check; the two tables equal C4 and C9.
- **Course source:** project text, Assignment 21; lesson 24 (Power BI on a live SSAS connection, filters per visual); LDS guide 9.1 (state what is left out).
- **Changes:** `Assignment 21/` (report, PDF, check, README); `DECISIONS.md` Q21; the root README (index row 21, folder tree).

## 18 Dec 2026: The report

### L-28: MDX headers and the report's sources in the repository
- **What happened:**
  - The query files of Assignments 15-18 now open like Assignment 19's: the title, the server and database, the reading each query implements (with its DECISIONS and log entries) and the SQL check it matches. Assignment 16's header states that Q1 counts a file every time it is used and Q2 each file once, and that switching is switching the measure, as the project text asks. Only comment lines changed: the code, with comments stripped, is the same as before.
  - `report/` holds the report's LaTeX source and figures. The star schema is redrawn from the column list of the Assignment 3 README (`schema_v6.dot`), because the SSMS diagram is too small to read on a page. The cube screenshots (structure, Date hierarchies, calculations) come from the Visual Studio project, opened without changes. The data source view is also drawn from `DW_IS.dsv` (`cube_dsv.dot`) but is not used in the report: the cube-structure screenshot already shows it.
  - The root README names the `report/` folder and Power BI, and says when Assignments 19-21 were checked.
- **Changes:** the four query files (comments only); `report/`; the root README. No result changed. A15-A18 are Part 2 code, so nothing goes in `CHANGES_after_Part1.md`.

## 22 Dec 2026: The team's review of the dashboards and the report

### L-29: Assignments 20 and 21 revised, and the report finished
- **Where it comes from:** on 21 Dec Diandra rebuilt Assignments 19, 20 and 21 on her own computer and checked every number against the READMEs. Assignment 19 was fine. For Assignment 20 she proposed straight lines instead of smoothed ones, a category slicer, the event names in the chart titles, and calling 19:00 "the first full hour after the shooting", since 18:11 falls inside the 18:00 bar. For Assignment 21 she pointed out that the page compares Trump with all users but only gave the result with repeats, and built the tables without repeats, plus a title that explains the dark bars of the hourly chart. The same day Leslie reviewed the report (the link to the repository, the star schema figure, figure sizes, a conclusion, consistent terms) and sent layout ideas for both dashboards: totals at the top, a donut of the categories, slicers and a "key insights" section.
- **What we changed:**
  - Assignment 20: Diandra's page, with straight lines, the slicer (saved on *All*, it filters every visual except the category chart), the event names in the titles and "first full hour". The two totals are tables, because the cards round to 406K and 244K. The note now starts with the key insights.
  - Assignment 21: Diandra's tables with and without repeats (Flags > Repeat = *First time*) and her title for the hourly chart. New check C10 in `Assignment21_check.sql` gives both readings in plain SQL. The note gives both and adds the 2024 line.
  - Both: the same colours for the categories the notes talk about (Campaign and candidates purple, Biden, Democrats and the left dark blue, Justice, FBI and conspiracy theories dark red, Election and January 6 gold, the rest grey), with a colour key under the chart title instead of a legend cut at 9 of 14 names. The Sort and Filter buttons on the tables are hidden for the export.
  - The report: the star schema redrawn so no line crosses another (`report/figures/schema_v7.dot`), with a note that the cube has six dimensions (no post dimension, W16, and the user table twice). The dashboards are included as the exported PDFs, so they stay sharp when zoomed. A short conclusion, the without-repeats result of Assignment 21, the dark bars and "first full hour".
- **Considered and not changed:**
  - KPI cards at the top of the dashboards: the new Card visual rounds the numbers (1K for 1,237, see L-27) and can't switch it off, so the totals stay in tables.
  - Donut charts of the categories: they repeat what the stacked charts show, and a donut with 14 slices is hard to read. The numbers in the mockups were placeholders, not ours, so nothing was taken from them.
  - A Month slicer on Assignment 21: the note and the checks are for the whole of 2022, so the page stays on the year.
  - A table of contents: the report has to fit in 10 pages, and its numbered sections follow the assignments.
  - The thousands separator of the Posts measure in the tables ("1237") comes from the cube's format, and changing it means deploying the cube again.
- **Evidence (22 Dec):** C10 on the server: 2022, 1,237 posts, 5,895,853 engagement events with repeats and 2,460,457 without, 3,300.49 and 1,267.55 likes per post against 30.14 and 13.81 for all users (ratio 109.5 and 91.8), share of all engagement 17.19% and 14.64%. 2024: ratio 115.1 and 74.8. The exported pages show exactly these numbers and the ones of L-26 and L-27 (406,148, 244,303, 8,477).
- **Course source:** project text, Assignments 20 and 21 (interactive dashboards), lesson 24 (Power BI on a live SSAS connection: slicers, filters per visual, edit interactions) and D4b (results that compare users also without repeats).
- **Changes:** `Assignment 20/` (report, PDF, README), `Assignment 21/` (report, PDF, check C10, README), `DECISIONS.md` (D4b, Q20, Q21), the root README (rows 20 and 21) and `report/`. `Assignment20&A21_dashboard_Diandra.pbix`, the combined file used for the review, was removed from the repository: its two pages are now the two dashboard files.
