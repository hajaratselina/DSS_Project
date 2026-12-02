-- =====================================================================
-- Assignment 7 · check after Load_Facts.dtsx (read-only), schema v6
-- FACT_EVENTS_IS against the server's events table, the pre-check
-- (23 Nov) and the v6 decisions (DECISION_LOG.md L-01, L-02, L-07, L-09).
-- Expected values in the comments; "0" means any other value is an error.
-- =====================================================================
USE Group_ID_21_DB;
GO

-- F1. Rows: the fact table holds every server event once
SELECT (SELECT COUNT_BIG(*) FROM ProjectAdditionalData2627.dbo.events) AS server_events,   -- 39,457,587
       (SELECT COUNT_BIG(*) FROM Group_ID_21.FACT_EVENTS_IS)            AS fact_events,     -- 39,457,587
       (SELECT COUNT(DISTINCT event_id) FROM Group_ID_21.FACT_EVENTS_IS) AS distinct_event_ids;
GO

-- F2. Events per type (LI 25,345,226 · RET 9,763,673 · REP 3,313,991 · CR 1,034,697)
--     date and hour unknown: 0 for CR; for LI, RET and REP their exact-midnight events (pre-check C6)
SELECT t.event_type_code, COUNT_BIG(*) AS events,
       SUM(CAST(f.is_repeat AS INT))          AS repeats,
       SUM(CAST(f.time_from_post AS INT))     AS time_from_post,
       SUM(CASE WHEN f.date_key = -1 THEN 1 ELSE 0 END) AS date_unknown,
       SUM(CASE WHEN f.time_key = -1 THEN 1 ELSE 0 END) AS hour_unknown
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
GROUP BY t.event_type_code
ORDER BY t.event_type_code;
GO

-- F3. Unknown members and the decisions of the pre-check
SELECT SUM(CASE WHEN f.post_key = -1 THEN 1 ELSE 0 END)        AS post_unknown,          -- only the events of the one corrupted map row
       SUM(CASE WHEN f.actor_user_key = -1 THEN 1 ELSE 0 END)  AS actor_unknown,         -- 5,764,842
       SUM(CASE WHEN f.date_key = -1 THEN 1 ELSE 0 END)        AS date_unknown,          -- 729,844 (non-CR midnights, L-01) + pre-check C7 cap_time
       SUM(CASE WHEN f.time_key = -1 THEN 1 ELSE 0 END)        AS hour_unknown,          -- the same as date_unknown
       SUM(CASE WHEN f.date_usable = 0 THEN 1 ELSE 0 END)      AS date_not_usable,       -- the same as date_unknown
       SUM(CAST(f.dominant_post AS INT))                       AS dominant_post_events   -- 405,288 (the eight retruth rows)
FROM Group_ID_21.FACT_EVENTS_IS f;
GO

-- F4. Merged post ids: their creation events are repeats (144,420 expected, minus the corrupted one if it is a CR)
SELECT COUNT_BIG(*) AS cr_events, SUM(CAST(f.is_repeat AS INT)) AS cr_repeats,
       COUNT_BIG(*) - SUM(CAST(f.is_repeat AS INT)) AS posts_counted   -- one creation per post
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
WHERE t.event_type_code = 'CR';
GO

-- F5. Same events as on the server (sample of 1 in 1,000 ids, compared column by column)
SELECT COUNT_BIG(*) AS compared,
       SUM(CASE WHEN m.post_id IS NOT NULL AND p.post_id <> s.truth_id THEN 1 ELSE 0 END) AS direct_post_differs,   -- 0
       SUM(CASE WHEN s.user_id <> -1 AND u.user_id <> s.user_id THEN 1 ELSE 0 END)  AS user_differs,   -- 0
       SUM(CASE WHEN CAST(s.event_type AS NVARCHAR(5)) <> t.event_type_code THEN 1 ELSE 0 END) AS type_differs   -- 0
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN ProjectAdditionalData2627.dbo.events s ON s.event_id = f.event_id
JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
JOIN Group_ID_21.DIM_POST_IS p ON p.post_key = f.post_key
JOIN Group_ID_21.DIM_USER_IS u ON u.user_key = f.actor_user_key
LEFT JOIN Group_ID_21.DIM_POST_IS m ON m.post_id = s.truth_id     -- found directly?
WHERE f.event_id % 1000 = 0;
GO

-- F6. Constraints are trusted (checked by the last task of the package):
--     8 foreign keys and 1 check constraint, is_disabled = 0 and is_not_trusted = 0 everywhere
SELECT 'foreign key' AS kind, name, is_disabled, is_not_trusted
FROM sys.foreign_keys
WHERE parent_object_id = OBJECT_ID('Group_ID_21.FACT_EVENTS_IS')
UNION ALL
SELECT 'check', name, is_disabled, is_not_trusted
FROM sys.check_constraints
WHERE parent_object_id = OBJECT_ID('Group_ID_21.FACT_EVENTS_IS')
ORDER BY kind, name;
GO

-- F7. The indicators on the fact table
SELECT SUM(CAST(f.post_created AS INT))                          AS posts_created,          -- 890,277 (= F4 posts_counted)
       SUM(CASE WHEN f.category_key = -1 THEN 1 ELSE 0 END)      AS category_unknown,       -- 1 (the event on the unknown post)
       SUM(CASE WHEN f.category_key <> p.category_key THEN 1 ELSE 0 END) AS category_differs_from_post,  -- 0
       SUM(CAST(f.media_count AS BIGINT))                        AS media_links_on_facts,
       SUM(CAST(f.media_kb AS BIGINT)) / 1048576.0               AS media_gb_every_use,
       SUM(CAST(f.media_kb_first_use AS BIGINT)) / 1048576.0     AS media_gb_each_file_once,
       SUM(CASE WHEN f.post_created = 0 AND f.media_kb <> 0 THEN 1 ELSE 0 END) AS media_off_creation_rows  -- 0
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_POST_IS p ON p.post_key = f.post_key;
GO

-- F8. Media coverage for Assignment 16: posts with media but no counted creation event on the server
SELECT COUNT_BIG(*)                                   AS posts_with_media,                 -- 137,837
       SUM(CASE WHEN c.post_key IS NULL THEN 1 ELSE 0 END) AS without_server_creation,     -- their media are missing from A16 (report)
       SUM(CAST(p.media_kb AS BIGINT)) / 1048576.0    AS media_gb_all_posts                -- 72.5 GB (Assignment 4)
FROM Group_ID_21.DIM_POST_IS p
LEFT JOIN (SELECT DISTINCT post_key FROM Group_ID_21.FACT_EVENTS_IS WHERE post_created = 1) c ON c.post_key = p.post_key
WHERE p.media_count > 0;
GO

-- F9. The v6 rules, row by row (every column 0)
SELECT
    -- L-09: flags_key is the flag formula (the check constraint enforces it too)
    SUM(CASE WHEN f.flags_key <> CAST(f.is_repeat AS INT) + 2 * CAST(f.dominant_post AS INT)
                               + 4 * CAST(f.post_created AS INT) + 8 * CAST(f.media_known AS INT)
             THEN 1 ELSE 0 END)                                                       AS bad_flags_key,
    -- post_created = a creation event that is not a repeat
    SUM(CASE WHEN CAST(f.post_created AS INT) <> CASE WHEN t.event_type_code = 'CR' AND f.is_repeat = 0 THEN 1 ELSE 0 END
             THEN 1 ELSE 0 END)                                                       AS bad_post_created,
    -- L-02: media_known = the post has media data (media_count filled in DIM_POST)
    SUM(CASE WHEN CAST(f.media_known AS INT) <> CASE WHEN p.media_count IS NOT NULL THEN 1 ELSE 0 END
             THEN 1 ELSE 0 END)                                                       AS bad_media_known,
    -- L-01: date_usable = 0 exactly when the date is -1 (creations take their post's keys)
    SUM(CASE WHEN f.time_from_post = 0 AND CAST(f.date_usable AS INT) <> CASE WHEN f.date_key = -1 THEN 0 ELSE 1 END THEN 1 ELSE 0 END) AS date_usable_vs_key,
    -- the hour is unknown exactly when the date is unknown
    SUM(CASE WHEN (f.date_key = -1 AND f.time_key <> -1) OR (f.date_key <> -1 AND f.time_key = -1) THEN 1 ELSE 0 END) AS date_hour_disagree,
    -- creation events carry their post's Eastern date and hour
    SUM(CASE WHEN f.time_from_post = 1
              AND (f.date_key <> p.created_date_key OR f.time_key <> p.created_time_key) THEN 1 ELSE 0 END) AS creation_keys_differ,
    -- every exact-midnight like, retruth or reply has date and hour -1
    SUM(CASE WHEN f.time_from_post = 0 AND CAST(f.event_time AS TIME) = '00:00:00'
              AND (f.date_key <> -1 OR f.time_key <> -1) THEN 1 ELSE 0 END)           AS midnight_with_date,
    -- and no other like, retruth or reply lost its date
    SUM(CASE WHEN f.time_from_post = 0 AND CAST(f.event_time AS TIME) <> '00:00:00'
              AND f.date_key = -1 THEN 1 ELSE 0 END)                                  AS other_without_date      -- 0, or pre-check C7 cap_time
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
JOIN Group_ID_21.DIM_POST_IS p       ON p.post_key = f.post_key;
GO

-- F10. L-07: the date and hour keys are the US Eastern day and hour of the UTC event_time
--      (sample of 1 in 1,000 ids, events with a known date; both columns 0)
SELECT COUNT_BIG(*) AS compared,
       SUM(CASE WHEN f.date_key <> CONVERT(INT, CONVERT(CHAR(8), CAST(x.et AS DATE), 112)) THEN 1 ELSE 0 END) AS bad_date_key,
       SUM(CASE WHEN f.time_key <> DATEPART(HOUR, x.et) THEN 1 ELSE 0 END)                                 AS bad_time_key
FROM Group_ID_21.FACT_EVENTS_IS f
CROSS APPLY (SELECT f.event_time AT TIME ZONE 'UTC' AT TIME ZONE 'Eastern Standard Time' AS et) x
WHERE f.event_id % 1000 = 0 AND f.date_key <> -1;
GO

-- F11. Events per combination of flags (L-09): for the report and the cube
SELECT g.flags_key, g.repeat_label, g.dominant_label, g.created_label, g.media_label,
       COUNT_BIG(f.event_key) AS events
FROM Group_ID_21.DIM_FLAGS_IS g
LEFT JOIN Group_ID_21.FACT_EVENTS_IS f ON f.flags_key = g.flags_key
GROUP BY g.flags_key, g.repeat_label, g.dominant_label, g.created_label, g.media_label
ORDER BY g.flags_key;
GO
