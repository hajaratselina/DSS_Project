-- Assignment 8 · Independent check of the SSIS package A8_night_day(_IS).dtsx
-- Recomputes the same per-user counts with plain SQL and prints the totals.
-- They must equal the row counts of the package (users) and its kept rows (sum of the four counters).
-- READ-ONLY: only SELECTs.
USE Group_ID_21_DB;
GO

-- ===== Full table (FACT_EVENTS_IS) =====
-- Expected (1 Dec, after the A7 reload): users 249,421 | posts night 321,033 | posts day 569,244
--                                          likes night 10,403,923 | likes day 10,779,249  (sum = 22,073,449)
WITH e AS (
    SELECT CASE WHEN t.event_type_code = 'CR' THEN f.author_user_key ELSE f.actor_user_key END AS user_key,
           CASE WHEN t.event_type_code = 'CR' AND f.is_repeat = 0 AND d.day_night = 'Night' THEN 1 ELSE 0 END AS pn,
           CASE WHEN t.event_type_code = 'CR' AND f.is_repeat = 0 AND d.day_night = 'Day'   THEN 1 ELSE 0 END AS pd,
           CASE WHEN t.event_type_code = 'LI' AND d.day_night = 'Night' THEN 1 ELSE 0 END AS ln,
           CASE WHEN t.event_type_code = 'LI' AND d.day_night = 'Day'   THEN 1 ELSE 0 END AS ld
    FROM Group_ID_21.FACT_EVENTS_IS f
    JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    JOIN Group_ID_21.DIM_TIME_IS d       ON d.time_key = f.time_key
    WHERE f.time_of_day_usable = 1
),
per_user AS (
    SELECT user_key, SUM(pn) AS post_night, SUM(pd) AS post_day, SUM(ln) AS like_night, SUM(ld) AS like_day
    FROM e
    WHERE user_key <> -1
    GROUP BY user_key
    HAVING SUM(pn + pd + ln + ld) > 0
)
SELECT 'FACT_EVENTS_IS' AS fact_table, COUNT(*) AS users,
       SUM(post_night) AS post_night, SUM(post_day) AS post_day,
       SUM(like_night) AS like_night, SUM(like_day) AS like_day
FROM per_user;
GO

-- ===== Sample (FACT_EVENTS_python), for the manual check the brief suggests =====
-- Expected (before the reload): users 19,633 | 881 | 1,537 | 194,510 | 195,086  (sum = 392,014)
WITH e AS (
    SELECT CASE WHEN t.event_type_code = 'CR' THEN f.author_user_key ELSE f.actor_user_key END AS user_key,
           CASE WHEN t.event_type_code = 'CR' AND f.is_repeat = 0 AND d.day_night = 'Night' THEN 1 ELSE 0 END AS pn,
           CASE WHEN t.event_type_code = 'CR' AND f.is_repeat = 0 AND d.day_night = 'Day'   THEN 1 ELSE 0 END AS pd,
           CASE WHEN t.event_type_code = 'LI' AND d.day_night = 'Night' THEN 1 ELSE 0 END AS ln,
           CASE WHEN t.event_type_code = 'LI' AND d.day_night = 'Day'   THEN 1 ELSE 0 END AS ld
    FROM Group_ID_21.FACT_EVENTS_python f
    JOIN Group_ID_21.DIM_EVENT_TYPE_python t ON t.event_type_key = f.event_type_key
    JOIN Group_ID_21.DIM_TIME_python d       ON d.time_key = f.time_key
    WHERE f.time_of_day_usable = 1
),
per_user AS (
    SELECT user_key, SUM(pn) AS post_night, SUM(pd) AS post_day, SUM(ln) AS like_night, SUM(ld) AS like_day
    FROM e
    WHERE user_key <> -1
    GROUP BY user_key
    HAVING SUM(pn + pd + ln + ld) > 0
)
SELECT 'FACT_EVENTS_python' AS fact_table, COUNT(*) AS users,
       SUM(post_night) AS post_night, SUM(post_day) AS post_day,
       SUM(like_night) AS like_night, SUM(like_day) AS like_day
FROM per_user;
GO
