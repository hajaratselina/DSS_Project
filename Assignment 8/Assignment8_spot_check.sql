-- Assignment 8 · Spot check by hand (the manual check on single users the brief suggests): a few users recomputed one by one
-- Compare each row with the same user_key in the packages' output (results\night_day_IS.csv / results\night_day_python.csv).
-- The users cover the edge cases: a heavy poster, almost no night posts, only night posts (no score),
-- a user without a username, and normal users of the sample.
-- READ-ONLY: only SELECTs. Night = 20:00-07:59, US Eastern (DIM_TIME.day_night, schema v6).
USE Group_ID_21_DB;
GO

-- ===== Full table (FACT_EVENTS_IS) =====
-- 14059 TUBA1956 (most posts) · 12603 MichaelDC519 (3 night / 6,554 day posts) · 2165 TheExecutioner (89 night / 0 day posts)
-- 119491 (no username) · 7 Trump
-- Expected (Diandra's run of 1 Dec; the rerun must give the same) (user: post_night, post_day, like_night, like_day, like_night_norep, like_day_norep):
--   7: 0, 20, 104, 115, 102, 112          2165: 89, 0, 252, 245, 243, 241
--   12603: 3, 6554, 155244, 160552, 23433, 25032
--   14059: 2320, 5947, 850827, 883538, 68468, 75684          119491: 0, 0, 1, 0, 1, 0
WITH e AS (
    SELECT CASE WHEN t.event_type_code = 'CR' THEN f.author_user_key ELSE f.actor_user_key END AS user_key,
           t.event_type_code AS code, f.is_repeat, d.day_night
    FROM Group_ID_21.FACT_EVENTS_IS f
    JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    JOIN Group_ID_21.DIM_TIME_IS d       ON d.time_key = f.time_key
    WHERE f.time_of_day_usable = 1
      AND t.event_type_code IN ('CR', 'LI')
      AND (CASE WHEN t.event_type_code = 'CR' THEN f.author_user_key ELSE f.actor_user_key END)
          IN (14059, 12603, 2165, 119491, 7)
),
c AS (
    SELECT user_key,
           SUM(CASE WHEN code = 'CR' AND is_repeat = 0 AND day_night = 'Night' THEN 1 ELSE 0 END) AS post_night,
           SUM(CASE WHEN code = 'CR' AND is_repeat = 0 AND day_night = 'Day'   THEN 1 ELSE 0 END) AS post_day,
           SUM(CASE WHEN code = 'LI' AND day_night = 'Night' THEN 1 ELSE 0 END) AS like_night,
           SUM(CASE WHEN code = 'LI' AND day_night = 'Day'   THEN 1 ELSE 0 END) AS like_day,
           SUM(CASE WHEN code = 'LI' AND is_repeat = 0 AND day_night = 'Night' THEN 1 ELSE 0 END) AS like_night_norep,
           SUM(CASE WHEN code = 'LI' AND is_repeat = 0 AND day_night = 'Day'   THEN 1 ELSE 0 END) AS like_day_norep
    FROM e
    GROUP BY user_key
)
SELECT 'IS' AS copy, c.*,
       CAST(post_night AS FLOAT) / NULLIF(post_day, 0)               AS post_score,
       CAST(like_night AS FLOAT) / NULLIF(like_day, 0)               AS like_score,
       CAST(like_night_norep AS FLOAT) / NULLIF(like_day_norep, 0)   AS like_score_norep,
       u.username, u.follower_count
FROM c JOIN Group_ID_21.DIM_USER_IS u ON u.user_key = c.user_key
ORDER BY c.user_key;
GO

-- ===== Sample (FACT_EVENTS_python) =====
-- 431 swig (0 night / 5 day posts) · 521 WallStreetApes · 536 GeorgeBalloutine · 149 billy (only a night post) · 5 DC_Draino (no posts)
-- Expected (Diandra's run of 1 Dec; the rerun must give the same):
--   5: 0, 0, 7, 13, 4, 11          149: 1, 0, 17, 15, 14, 14          431: 0, 5, 216, 226, 115, 97
--   521: 4, 2, 339, 307, 179, 170          536: 4, 1, 166, 182, 86, 103
WITH e AS (
    SELECT CASE WHEN t.event_type_code = 'CR' THEN f.author_user_key ELSE f.actor_user_key END AS user_key,
           t.event_type_code AS code, f.is_repeat, d.day_night
    FROM Group_ID_21.FACT_EVENTS_python f
    JOIN Group_ID_21.DIM_EVENT_TYPE_python t ON t.event_type_key = f.event_type_key
    JOIN Group_ID_21.DIM_TIME_python d       ON d.time_key = f.time_key
    WHERE f.time_of_day_usable = 1
      AND t.event_type_code IN ('CR', 'LI')
      AND (CASE WHEN t.event_type_code = 'CR' THEN f.author_user_key ELSE f.actor_user_key END)
          IN (431, 521, 536, 149, 5)
),
c AS (
    SELECT user_key,
           SUM(CASE WHEN code = 'CR' AND is_repeat = 0 AND day_night = 'Night' THEN 1 ELSE 0 END) AS post_night,
           SUM(CASE WHEN code = 'CR' AND is_repeat = 0 AND day_night = 'Day'   THEN 1 ELSE 0 END) AS post_day,
           SUM(CASE WHEN code = 'LI' AND day_night = 'Night' THEN 1 ELSE 0 END) AS like_night,
           SUM(CASE WHEN code = 'LI' AND day_night = 'Day'   THEN 1 ELSE 0 END) AS like_day,
           SUM(CASE WHEN code = 'LI' AND is_repeat = 0 AND day_night = 'Night' THEN 1 ELSE 0 END) AS like_night_norep,
           SUM(CASE WHEN code = 'LI' AND is_repeat = 0 AND day_night = 'Day'   THEN 1 ELSE 0 END) AS like_day_norep
    FROM e
    GROUP BY user_key
)
SELECT 'python' AS copy, c.*,
       CAST(post_night AS FLOAT) / NULLIF(post_day, 0)               AS post_score,
       CAST(like_night AS FLOAT) / NULLIF(like_day, 0)               AS like_score,
       CAST(like_night_norep AS FLOAT) / NULLIF(like_day_norep, 0)   AS like_score_norep,
       u.username, u.follower_count
FROM c JOIN Group_ID_21.DIM_USER_python u ON u.user_key = c.user_key
ORDER BY c.user_key;
GO
