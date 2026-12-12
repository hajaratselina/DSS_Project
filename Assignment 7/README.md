# Assignment 7: Load the `_IS` tables with SSIS

**In short:** we load the `_IS` tables with SSIS, redoing the Assignment 1 event rules in SSIS. The dimensions match the `_python` copy. All 39,457,587 server events are loaded in 20 restartable chunks (our answer to the table's size, and to a connection that dropped once halfway through) and checked against the server. 729,844 placeholder dates get the unknown date.

The SSIS project `Assignment7_SSIS` loads the `_IS` copy of the warehouse (`Group_ID_21_DB`, schema `Group_ID_21`):
- **the 7 dimension tables from the Assignment 4 CSVs** (`dw_csv`, schema v6), like Assignment 5;
- **the fact table from the server's full events table** `ProjectAdditionalData2627.dbo.events` (39,457,587 events, 2022-2024), with the Assignment 1 event preprocessing done in SSIS. As the clarification sheet says, from here on (Assignments 7-21) we only use these server events. The dimensions can have rows with no fact (for example the ARFF posts of 2025-2026).

Built with Visual Studio Community and *SQL Server Integration Services Projects 2022+*, targeting SQL Server 2022.

## Files

| File | What it is |
|---|---|
| `Assignment7_SSIS/` | the SSIS project: `Load_Dimensions.dtsx`, `Load_Facts.dtsx`, the shared connection `DW.conmgr`, `Assignment7_SSIS.dtproj` / `.slnx` |
| `Assignment7_precheck.sql` | read-only checks we ran **before** the fact load: do the server's events find their (US Eastern) dates, posts and users in our dimensions, and which timestamps are placeholders (C6, C7)? |
| `Assignment7_SSIS_guide_part1_dimensions.md` | *supporting material:* step-by-step build of `Load_Dimensions.dtsx` |
| `Assignment7_SSIS_guide_part2_facts.md` | *supporting material:* step-by-step build of `Load_Facts.dtsx`, including the chunked full load (section 7) |
| `Assignment7_SSIS_guide_part3_v5.md` | *supporting material:* the changes to both packages for schema v5 (25 Nov) |
| `Assignment7_SSIS_guide_part4_v6.md` | *supporting material:* the changes to both packages for schema v6 (28 Nov): `DIM_FLAGS`, quarter and season keys, US Eastern keys, placeholder dates, `media_known`, `flags_key`, `StartFrom` |
| `Assignment7_check_dimensions.sql` | after the dimension load: the 7 `_IS` dimensions vs the `_python` ones (D1), and the v6 values: quarter and season keys, day parts, flags, linked accounts, Eastern creation keys (D2-D6) |
| `Assignment7_check_facts.sql` | after the fact load: `FACT_EVENTS_IS` vs the server (F-F8), the v6 rules row by row (F9), the Eastern keys vs SQL Server's own conversion (F10), and events per flag combination (F11) |
| `Assignment7_restart_point.sql` | where to restart the chunked load after a dropped connection |
| `Assignment7_assumption_checks.sql` | ten read-only checks of our assumptions on the loaded `_IS` tables (C1-C8 on 25 Nov, all re-run on v6 on 1 Dec plus C9-C10, the busiest days in Eastern time); results in `DECISIONS.md` and `DECISION_LOG.md` L-04 |

**The four guides are supporting material**: the notes we built the packages from. What we're handing in is the SSIS project and the check scripts. **The guides build on each other:** parts 1 and 2 build the two packages for schema v4, part 3 adds the v5 changes and part 4 the v6 ones. The saved packages are the result of all four.

**Running the project on another computer:**
- **Password:** the repository doesn't hold one. Visual Studio runs a package from the saved files, so a password that's only typed in (protection level *DontSaveSensitive*) never reaches the run (login error 0x80040E4D). To run it: set the project's protection level to *EncryptSensitiveWithUserKey* (Properties -> Security; let it update the packages), open `DW.conmgr`, type the password, tick *Save my password*, *Test Connection*, and save all. The password is then stored encrypted, for your Windows account only. **Before committing:** set the project **and every package** back to *DontSaveSensitive* and save all. That removes the saved password. The project and its packages always need the same protection level, or the build fails. Assignments 8 and 9 work the same way.
- **File paths:** SSIS stores full paths. The seven flat-file connections in `Load_Dimensions.dtsx` point to `...\LDS-repo\dw_csv\dim_*.csv`, and the one in `Load_Facts.dtsx` to `...\LDS-repo\cleaned\post_id_map.csv`, in the folder on the computer that built them. On another computer, open each connection manager, pick the same file in your own copy of the repository (*Browse...*), and save.

## Package 1: `Load_Dimensions.dtsx`

`Execute SQL` (empty the `_IS` tables, facts first) -> 7 Data Flows in foreign-key order (`DIM_DATE`, `DIM_TIME`, `DIM_EVENT_TYPE`, `DIM_CATEGORY`, `DIM_FLAGS`, `DIM_USER`, `DIM_POST`). Each one is: Flat File Source (UTF-8, text qualifier `"`, typed columns, empty field = NULL) -> Data Conversion of the 0/1 flags to Boolean (flags, users and posts) -> OLE DB Destination in fast load (keep nulls, table lock, batches of 10,000).

**Result (v6, 30 Nov; the same on the 1 Dec reload):** every `_IS` dimension is identical to its `_python` twin (same row counts, 0 rows in only one copy): 1,691 dates, 25 hours, 4 event types, 15 categories, 16 flag rows, 487,297 users, 929,592 posts. The v6 values check out (D2-D6 all 0): quarter and season keys, nested day parts, the 16 flag keys, 126 user ids linked to the lowest id of their username (204 ids under 78 usernames), and the Eastern creation keys of 9,295 sampled posts vs SQL Server's own conversion. (v5, 25 Nov: the same, without the flags. Under schema v4, 23 Nov, the same package also loaded 184,876 media files, 71,962 hashtags and the two bridge tables, all identical too.)

## Package 2: `Load_Facts.dtsx`

```
Cache post_id_map → For Loop over 20 chunks of truth_id [Delete chunk → FACT_EVENTS] → Check foreign keys
```

The `FACT_EVENTS` Data Flow:
- **OLE DB Source** on the server: the events' five columns, cast on the server to the types the lookups expect (`event_type` is a `text` column -> `NVARCHAR(5)`; the ids -> `BIGINT`), the chunk filter on `truth_id`, `is_repeat` from `ROW_NUMBER() OVER (PARTITION BY event_type, truth_id, user_id ORDER BY event_id)`, and (v6) the timestamp in US Eastern time with `AT TIME ZONE 'UTC' AT TIME ZONE 'Eastern Standard Time'`. That's the only SQL in the data flow (`DECISIONS.md` L3): in SSIS, `is_repeat` would need a blocking Sort over 39.5 million rows, and SSIS expressions have no time-zone function.
- **Lookups** (full cache): event type; the post directly; for the 144,420 post ids merged in Assignment 1, `post_id_map.csv` (held in a Cache Transform) and then the kept post. The acting user. A post or user that isn't found -> the unknown member -1 (counted by `Assignment7_check_facts.sql`). An event type that isn't found fails the package (the pre-check found none; L6).
- **Union All** of the two post paths, then two **Derived Columns**: creation events take their post's time; date and hour keys in US Eastern time. A like, retruth or reply at exact midnight gets the unknown date and hour (v6, L-01; under v5 only the hour). The 144,420 creation events of merged ids get `is_repeat = 1` (L2); `event_key` = the server's `event_id`. **Schema v5:** the post's `category_key` on every event; `post_created` = 1 on a creation that isn't a repeat. The post's media numbers on that row (W16). **Schema v6:** `media_known` (the post has media data) and `flags_key` (the flag formula, no lookup); the post lookups also return the post's Eastern creation keys.
- **OLE DB Destination** in fast load, committing every 100,000 rows. *Check constraints* stayed ticked in the saved package, so the keys were checked during the load too; the last task re-checks every foreign key (`WITH CHECK CHECK CONSTRAINT ALL`, L4).

**Pre-check (23 Nov, again for v6 on 1 Dec):** every server event date, also as a US Eastern day, falls inside the date dimension; 2,077,007 events point to the 144,420 merged post ids (exactly the rows of `post_id_map.csv`). Every acting user is in the user dimension; 729,844 non-creation events are at exact midnight. No event is at the sample's cap time, and the 4 events in the last 10 ms of a day are real times, as many as you'd expect by chance (C7).

**Why chunks:** the first full load (24 Nov) lost its connection after 1,026,585 rows (*TCP Provider: connection forcibly closed by the remote host*). So now the load runs in 20 chunks of 120,000 `truth_id`s, each deleting and reloading its own rows (a chunk holds whole posts, so the repeats still get numbered right). After a failure, `Assignment7_restart_point.sql` tells you which chunk to restart from.

**Result (24 Nov under v4; reloaded under v5 on 25 Nov and under v6 on 1 Dec, then again on 2 Dec after the schema script was run by mistake and emptied the tables; same counts apart from the unknown dates under v6):** 20 chunks, success. `Assignment7_check_facts.sql` on v6:

| Check | Result |
|---|---|
| Rows | server 39,457,587 = `FACT_EVENTS_IS` 39,457,587 = distinct `event_id`s |
| Per type | `LI` 25,345,226; `RET` 9,763,673; `REP` 3,313,991; `CR` 1,034,697 (= server) |
| Repeats | `LI` 13,238,008; `RET` 4,411,786; `REP` 1,029,128; `CR` 144,420 (the merged posts' second creations) |
| Posts counted (`CR`, not repeat) | 890,277 |
| Creation time from the post | 1,034,696 (the one other `CR` is on the unknown post) |
| Unknown post / actor / date / hour | 1 / 5,764,842 / **729,844** / 729,844 (v5: 0 unknown dates) |
| Dominant-post events | 405,288 (1.03%) |
| Against the server (1 in 1,000 ids, 39,457 events) | 0 differing posts, users or types |
| Foreign keys | all 8 and the `flags_key` check enabled and trusted (v5: 7 foreign keys) |
| **v5:** posts created (`SUM(post_created)`) | 890,277 (= creations that are not repeats) |
| **v5:** category on the fact | 0 events differ from their post's category; 1 unknown (the unknown post) |
| **v5:** media on the creation rows | 154,849 links; **72.2 GB counting every use, 51.8 GB counting each file once**; 0 media numbers off the creation rows |
| **v5:** media coverage | of 137,837 posts with media (72.5 GB), 302 have no creation event on the server, so Assignment 16 sees 0.27 GB less |
| **v6:** the rules row by row (F9) | 0 wrong `flags_key`, `post_created`, `media_known`, `date_usable`, creation keys or midnight dates |
| **v6:** Eastern keys (F10, 38,726 events) | 0 dates and 0 hours differ from SQL Server's own conversion |
| **v6:** flag combinations (F11) | posts created 133,788 (media unknown) + 756,481 (media known) + 8 (dominant) = 890,277 |

The one event on the unknown post belongs to the corrupted row of `post_id_map.csv` (a source line that had two records in it, Assignment 1).

## Final check

We ran all four checks (`precheck`, `check_dimensions`, `check_facts`, `assumption_checks`) again on the final database. Every result in the tables above came out the same: 39,457,587 events loaded once each, the dimensions equal in both copies, 0 broken rules (F9-F11), the 9 constraints of `FACT_EVENTS_IS` enabled and trusted, media 72.21 / 51.82 GB, and flag combinations adding up to 890,277 posts.
