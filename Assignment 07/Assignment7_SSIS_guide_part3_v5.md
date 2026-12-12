# Assignment 7: SSIS guide, part 3 (changes for schema v5)

Schema v5 (25 Nov) drops the media and hashtag tables and their bridges, adds four indicators to the post, and adds the category, `post_created` and the media indicators to the fact table (`DECISIONS.md` W16). `Assignment3_DataWarehouse_v5.sql` recreated the `_IS` tables empty, so both packages needed a few changes and one more run each.

> **Version note (2 Dec):** the v5 script mentioned here isn't in the folder any more (it's in the Git history). Schema v6 replaced it, and part 4 lists the changes we made on top of this part.

Basics as in part 1 (section 0): double-click to edit, right-click -> *Execute Task* to test one box, **Shift+F5** to stop, **Ctrl+S** to save.

---

## A. `Load_Dimensions.dtsx`

### A1. Remove four Data Flows

In the **Control Flow**, select and **Delete** the Data Flow Tasks `DIM_MEDIA`, `DIM_HASHTAG`, `BRIDGE_POST_MEDIA`, `BRIDGE_POST_HASHTAG` (their arrows go with them). Then reconnect the chain with green arrows:

```
Empty _IS tables → DIM_DATE → DIM_TIME → DIM_EVENT_TYPE → DIM_CATEGORY → DIM_USER → DIM_POST
```

At the bottom, in **Connection Managers**, delete the four flat-file connections `dim_media`, `dim_hashtag`, `bridge_post_media`, `bridge_post_hashtag` (right-click -> Delete).

### A2. The SQL of *Empty _IS tables*

Double-click it -> *SQLStatement* -> **...** -> replace the text with:

```sql
DELETE FROM Group_ID_21.FACT_EVENTS_IS;
DELETE FROM Group_ID_21.DIM_POST_IS;
DELETE FROM Group_ID_21.DIM_USER_IS;
DELETE FROM Group_ID_21.DIM_CATEGORY_IS;
DELETE FROM Group_ID_21.DIM_EVENT_TYPE_IS;
DELETE FROM Group_ID_21.DIM_TIME_IS;
DELETE FROM Group_ID_21.DIM_DATE_IS;
```

### A3. The post file has new columns

`dim_post.csv` lost `has_media` and gained `media_count`, `media_kb`, `media_kb_first_use`, `hashtag_count` (after `reply_count`). The flat-file connection must read the new header:

1. Double-click the connection **`dim_post`** (Connection Managers).
2. **Columns** page: click **Reset Columns** (bottom right) and answer *Yes*. The preview now shows 27 columns, ending `... reply_count, media_count, media_kb, media_kb_first_use, hashtag_count, has_copied_counters, dominant_post`.
3. **Advanced** page: Reset Columns set every type back to string, so set all types again as in part 1, section 8 (D8), with these changes: **no `has_media`**, and

| Column | DataType | NULL allowed |
|---|---|---|
| `media_count` | four-byte signed integer [DT_I4] | yes |
| `media_kb` | four-byte signed integer [DT_I4] | yes |
| `media_kb_first_use` | four-byte signed integer [DT_I4] | yes |
| `hashtag_count` | four-byte signed integer [DT_I4] | |

4. OK. Open the `DIM_POST` Data Flow:
   - **Flat File Source**: double-click; if it asks to refresh the columns, *Yes*; **Columns** page: all ticked; *Retain null values* still ticked.
   - **Data Conversion**: `has_media` is gone. Keep `reposts_trump`, `has_copied_counters`, `dominant_post` -> Boolean [DT_BOOL] (if it shows a red ✖ for the missing column, open it and click OK; remove the `has_media` line if it is still listed).
   - **OLE DB Destination**: double-click -> if it warns about missing columns, *Yes*; **Mappings**: right-click -> **Map Items by Matching Names**, then set the three flags to their `Copy of ...` inputs. Check that the four new columns have a line and that nothing maps to `<ignore>`.

### A4. Run

**F5.** Expected on the arrows: `DIM_DATE` 1,691; `DIM_TIME` 25; `DIM_EVENT_TYPE` 4; `DIM_CATEGORY` 15; `DIM_USER` 487,297; `DIM_POST` 929,592. Then in SSMS run the updated `Assignment7_check_dimensions.sql` (6 tables, `_IS` = `_python`, 0 differing rows).

---

## B. `Load_Facts.dtsx`

Only the `FACT_EVENTS` Data Flow changes: the post lookups bring four more columns, and the two Derived Columns compute three more.

### B1. The two post lookups

Double-click **"Post direct"** -> **Connection** page -> replace the SQL query with:

```sql
SELECT post_id, post_key, author_user_key, category_key, created_at, dominant_post,
       media_count, media_kb, media_kb_first_use
FROM Group_ID_21.DIM_POST_IS
```

**Columns** page: keep `truth_id` -> `post_id`; tick also **`category_key`, `media_count`, `media_kb`, `media_kb_first_use`** (on the right). OK.

Do the same on **"Kept post"** (same query; join `kept_id` -> `post_id`; tick the same four extra columns, output aliases unchanged).

### B2. Union All

Double-click **Union All**: the four new columns appear; each must have both inputs filled (from the *mapped = false* and *mapped = true* branches). If a cell says `<ignore>`, pick the column of the same name. OK.

### B3. Derived Column "keys and flags"

Add one line:

| Derived Column Name | Expression |
|---|---|
| `category_f` | `ISNULL(category_key) ? -1 : category_key` |

### B4. Derived Column "date and hour"

Add four lines (they use `is_repeat_f` from the first Derived Column):

| Derived Column Name | Expression |
|---|---|
| `post_created` | `event_type == "CR" && !is_repeat_f` |
| `media_count_f` | `(event_type == "CR" && !is_repeat_f && !ISNULL(media_count)) ? media_count : 0` |
| `media_kb_f` | `(event_type == "CR" && !is_repeat_f && !ISNULL(media_kb)) ? media_kb : 0` |
| `media_kb_first_use_f` | `(event_type == "CR" && !is_repeat_f && !ISNULL(media_kb_first_use)) ? media_kb_first_use : 0` |

(`post_created` = the post's counted creation: a `CR` event that is not a repeat, L2. The media numbers sit on that row only, so Assignment 16 is a sum by year; the unknown media of 2024 posts count as 0.)

### B5. Destination

Double-click the **OLE DB Destination** -> if it warns about new columns, *Yes* -> **Mappings**: add

| Destination column | Input column |
|---|---|
| `category_key` | `category_f` |
| `post_created` | `post_created` |
| `media_count` | `media_count_f` |
| `media_kb` | `media_kb_f` |
| `media_kb_first_use` | `media_kb_first_use_f` |

All other mappings stay as in part 2 (section 4.9). Nothing may be `<ignore>`.

### B6. Test, then the full load

1. **Test:** set the variable **`LastTruthId`** to `120000` (Variables window): the loop then runs only the first chunk (about 17 million events: long). For a short test use **`ChunkSize` = `2000`** and **`LastTruthId` = `2000`** instead: one chunk of the first 2,000 posts. **F5**, all green, then in SSMS `SELECT TOP 5 * FROM Group_ID_21.FACT_EVENTS_IS ORDER BY event_id;` (category filled, `post_created` 1 on the creation rows).
2. **Full load:** set back **`ChunkSize` = `120000`**, **`LastTruthId` = `2400000`**, **`StartFrom` = `0`**. Laptop plugged in, sleep off, VPN on. **F5** and leave it (several hours; last time it ran through the night). After a dropped link: Shift+F5, `Assignment7_restart_point.sql`, set `StartFrom` to its value, F5 (part 2, section 7.5).
3. **Check:** `Assignment7_check_facts.sql` (updated for v5: also the category, `post_created` and media checks).
