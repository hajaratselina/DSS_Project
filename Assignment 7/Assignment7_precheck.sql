-- =====================================================================
-- Assignment 7 · pre-check before the SSIS load (read-only), schema v6
-- Will every server event find its dimension rows in the _IS tables?
-- The _python dimensions hold exactly the rows the _IS dimensions will
-- get (same Assignment 4 CSVs, same keys), so they are used here.
-- Server: ProjectAdditionalData2627.dbo.events (39,457,587 events).
-- Each block returns one small grid (C1 ... C7); a few minutes in all.
-- v6: dates are US Eastern days (L-07), placeholders get -1 (L-01).
-- =====================================================================
USE Group_ID_21_DB;
GO

-- C1. Dates: do the server's event dates, as US Eastern days, fall inside our date dimension?
--     (by event type; CR events will take their post's time instead, see C4)
--     Expected: before_dim = after_dim = 0 for LI, RET and REP.
DECLARE @first date = (SELECT MIN(full_date) FROM Group_ID_21.DIM_DATE_python WHERE date_key <> -1);
DECLARE @last  date = (SELECT MAX(full_date) FROM Group_ID_21.DIM_DATE_python WHERE date_key <> -1);
SELECT CAST(e.event_type AS VARCHAR(5))                                        AS event_type,
       COUNT_BIG(*)                                                            AS events,
       MIN(e.[timestamp])                                                      AS first_event,
       MAX(e.[timestamp])                                                      AS last_event,
       @first                                                                  AS dim_first_day,
       @last                                                                   AS dim_last_day,
       SUM(CASE WHEN CAST(e.[timestamp] AT TIME ZONE 'UTC' AT TIME ZONE 'Eastern Standard Time' AS date) < @first THEN 1 ELSE 0 END) AS before_dim,
       SUM(CASE WHEN CAST(e.[timestamp] AT TIME ZONE 'UTC' AT TIME ZONE 'Eastern Standard Time' AS date) > @last  THEN 1 ELSE 0 END) AS after_dim,
       SUM(CASE WHEN e.[timestamp] IS NULL THEN 1 ELSE 0 END)                  AS no_time
FROM ProjectAdditionalData2627.dbo.events e
GROUP BY CAST(e.event_type AS VARCHAR(5))
ORDER BY event_type;
GO

-- C2. Posts: server truth_ids that are not a post_id of our post dimension
--     (expected: ids that Assignment 1 merged into another post, see post_id_map.csv)
SELECT COUNT_BIG(*)                  AS events_without_post,
       COUNT(DISTINCT e.truth_id)    AS truth_ids_without_post
FROM ProjectAdditionalData2627.dbo.events e
WHERE NOT EXISTS (SELECT 1 FROM Group_ID_21.DIM_POST_python p WHERE p.post_id = e.truth_id);
GO

-- C3. The 10 such truth_ids with most events (to look up in post_id_map.csv)
SELECT TOP 10 e.truth_id, COUNT_BIG(*) AS events
FROM ProjectAdditionalData2627.dbo.events e
WHERE NOT EXISTS (SELECT 1 FROM Group_ID_21.DIM_POST_python p WHERE p.post_id = e.truth_id)
GROUP BY e.truth_id
ORDER BY events DESC;
GO

-- C4. Creation events: does the post give a usable time, and is its date inside the date dimension?
SELECT COUNT_BIG(*)                                                       AS cr_events,
       SUM(CASE WHEN p.post_key IS NULL THEN 1 ELSE 0 END)                AS post_not_found,
       SUM(CASE WHEN p.post_key IS NOT NULL AND p.created_at IS NULL THEN 1 ELSE 0 END) AS post_without_time,
       SUM(CASE WHEN p.created_date_key = -1 THEN 1 ELSE 0 END)           AS post_date_unknown,
       MIN(p.created_at)                                                  AS first_post_time,
       MAX(p.created_at)                                                  AS last_post_time
FROM ProjectAdditionalData2627.dbo.events e
LEFT JOIN Group_ID_21.DIM_POST_python p ON p.post_id = e.truth_id
WHERE CAST(e.event_type AS VARCHAR(5)) = 'CR';
GO

-- C5. Users: acting users (other than -1) that are not in our user dimension
SELECT COUNT_BIG(*)               AS events_without_user,
       COUNT(DISTINCT e.user_id)  AS user_ids_without_user
FROM ProjectAdditionalData2627.dbo.events e
WHERE e.user_id <> -1
  AND NOT EXISTS (SELECT 1 FROM Group_ID_21.DIM_USER_python u WHERE u.user_id = e.user_id);
SELECT COUNT_BIG(*) AS events_unknown_user FROM ProjectAdditionalData2627.dbo.events WHERE user_id = -1;
GO

-- C6. Placeholders: non-creation events at exact midnight (v6: date and hour -1, date_usable = 0; L-01)
SELECT CAST(e.event_type AS VARCHAR(5))                                               AS event_type,
       COUNT_BIG(*)                                                                   AS events,
       SUM(CASE WHEN CAST(e.[timestamp] AS time) = '00:00:00' THEN 1 ELSE 0 END)      AS exact_midnight
FROM ProjectAdditionalData2627.dbo.events e
WHERE CAST(e.event_type AS VARCHAR(5)) <> 'CR'
GROUP BY CAST(e.event_type AS VARCHAR(5))
ORDER BY event_type;
GO

-- C7. The other placeholders of L-01 on the server.
--     The sample's end-of-day value 23:59:59.999 is stored here as the next day's 00:00:00.000
--     (datetime rounds .999 up), so C6 already counts it. The sample's cap 2026-09-20 13:59:59.999
--     would be stored as 14:00:00.000, which the midnight rule does not catch.
--     Expected: cap_time = 0 and near_end_of_day = 0. If either is not 0, stop and send it.
SELECT SUM(CASE WHEN e.[timestamp] = '2026-09-20T14:00:00' THEN 1 ELSE 0 END)                  AS cap_time,
       SUM(CASE WHEN CAST(e.[timestamp] AS time) >= '23:59:59.990' THEN 1 ELSE 0 END)           AS near_end_of_day,
       SUM(CASE WHEN CAST(e.[timestamp] AS time) = '00:00:00' THEN 1 ELSE 0 END)                AS exact_midnight   -- 729,844 (= C6)
FROM ProjectAdditionalData2627.dbo.events e
WHERE CAST(e.event_type AS VARCHAR(5)) <> 'CR';
GO
