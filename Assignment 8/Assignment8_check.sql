-- Assignment 8 · Independent check of the SSIS packages NightDay_IS.dtsx and NightDay_python.dtsx
-- Recomputes the per-user counts with plain SQL (the packages use no SQL beyond their source query)
-- and compares them with what the packages wrote (results\night_day_IS.csv, results\night_day_python.csv).
-- READ-ONLY: only SELECTs. Schema v6: hours are US Eastern; night = 20:00-07:59 (DIM_TIME.day_night).
--
-- N1  totals per copy: users and the four counters        (must equal the package's rows and column sums)
-- N2  posts counted against post_created                  (the same 890,277 posts as Assignment 7)
-- N3  edge cases: how many users get no score             (empty score = no day events)
-- N4  overall night/day ratios, for the report
-- N5  post scores by minimum number of posts, for the report (the package itself keeps every user)
--
-- Expected (Diandra's run of 1 Dec, the same rules; re-check after a reload):
--                  users     posts night  posts day  likes night  likes day   likes night/day without repeats
--   _IS          249,421       321,033     569,244   10,403,923  10,779,249   3,925,553 / 4,145,944
--   _python       19,633           881       1,537      194,510     195,086      81,086 /    81,816
USE Group_ID_21_DB;
GO

-- ===== N1. Totals per copy =====
WITH e AS (
    SELECT 'IS' AS copy,
           CASE WHEN t.event_type_code = 'CR' THEN f.author_user_key ELSE f.actor_user_key END AS user_key,
           t.event_type_code AS code, f.is_repeat, d.day_night
    FROM Group_ID_21.FACT_EVENTS_IS f
    JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    JOIN Group_ID_21.DIM_TIME_IS d       ON d.time_key = f.time_key
    WHERE f.time_of_day_usable = 1 AND t.event_type_code IN ('CR', 'LI')
    UNION ALL
    SELECT 'python',
           CASE WHEN t.event_type_code = 'CR' THEN f.author_user_key ELSE f.actor_user_key END,
           t.event_type_code, f.is_repeat, d.day_night
    FROM Group_ID_21.FACT_EVENTS_python f
    JOIN Group_ID_21.DIM_EVENT_TYPE_python t ON t.event_type_key = f.event_type_key
    JOIN Group_ID_21.DIM_TIME_python d       ON d.time_key = f.time_key
    WHERE f.time_of_day_usable = 1 AND t.event_type_code IN ('CR', 'LI')
),
per_user AS (
    SELECT copy, user_key,
           SUM(CASE WHEN code = 'CR' AND is_repeat = 0 AND day_night = 'Night' THEN 1 ELSE 0 END) AS post_night,
           SUM(CASE WHEN code = 'CR' AND is_repeat = 0 AND day_night = 'Day'   THEN 1 ELSE 0 END) AS post_day,
           SUM(CASE WHEN code = 'LI' AND day_night = 'Night' THEN 1 ELSE 0 END) AS like_night,
           SUM(CASE WHEN code = 'LI' AND day_night = 'Day'   THEN 1 ELSE 0 END) AS like_day,
           SUM(CASE WHEN code = 'LI' AND is_repeat = 0 AND day_night = 'Night' THEN 1 ELSE 0 END) AS like_night_norep,
           SUM(CASE WHEN code = 'LI' AND is_repeat = 0 AND day_night = 'Day'   THEN 1 ELSE 0 END) AS like_day_norep
    FROM e
    WHERE user_key <> -1
    GROUP BY copy, user_key
    HAVING SUM(CASE WHEN (code = 'CR' AND is_repeat = 0) OR code = 'LI' THEN 1 ELSE 0 END) > 0
)
SELECT 'N1' AS chk, copy, COUNT(*) AS users,
       SUM(post_night) AS post_night, SUM(post_day) AS post_day,
       SUM(like_night) AS like_night, SUM(like_day) AS like_day,
       SUM(like_night_norep) AS like_night_norep, SUM(like_day_norep) AS like_day_norep,
       -- N3: edge cases (an empty score = no day events of that kind)
       SUM(CASE WHEN post_night + post_day > 0 THEN 1 ELSE 0 END)               AS users_with_posts,
       SUM(CASE WHEN post_day = 0 AND post_night > 0 THEN 1 ELSE 0 END)         AS posts_only_at_night,
       SUM(CASE WHEN post_day = 0 THEN 1 ELSE 0 END)                            AS no_post_score,
       SUM(CASE WHEN like_day = 0 THEN 1 ELSE 0 END)                            AS no_like_score,
       -- N4: overall ratios for the report
       CAST(SUM(post_night) AS FLOAT) / NULLIF(SUM(post_day), 0)                AS overall_post_score,
       CAST(SUM(like_night) AS FLOAT) / NULLIF(SUM(like_day), 0)                AS overall_like_score,
       CAST(SUM(like_night_norep) AS FLOAT) / NULLIF(SUM(like_day_norep), 0)    AS overall_like_score_norep
FROM per_user
GROUP BY copy
ORDER BY copy;
-- Expected N3/N4: _IS 18,672 users with posts, 4,181 only at night, 234,930 without a post score, 74,768 without a like score,
--                 overall 0.564 (posts), 0.965 (likes), 0.947 (likes without repeats)
--                 _python 1,127 with posts, 295 only at night, 18,801 without a post score, 7,785 without a like score,
--                 overall 0.573, 0.997, 0.991
GO

-- ===== N2. Posts counted = posts created in Assignment 7 =====
-- Every post created (post_created = 1) has a usable hour, so night + day posts must equal SUM(post_created).
SELECT 'N2' AS chk,
       SUM(CAST(f.post_created AS INT)) AS posts_created,                                   -- expected 890,277
       SUM(CASE WHEN f.post_created = 1 AND f.time_of_day_usable = 1 THEN 1 ELSE 0 END) AS with_usable_hour  -- expected 890,277
FROM Group_ID_21.FACT_EVENTS_IS f;
GO

-- ===== N5. Post scores by minimum number of posts (full table) =====
-- A user with 1 or 2 posts gets a score like 0, 0.5 or 1 from a single post; the report reads the scores
-- from a minimum number of posts on. Night-only posters have posts but no score (no day posts).
WITH p AS (
    SELECT f.author_user_key AS user_key,
           SUM(CASE WHEN d.day_night = 'Night' THEN 1 ELSE 0 END) AS post_night,
           SUM(CASE WHEN d.day_night = 'Day'   THEN 1 ELSE 0 END) AS post_day
    FROM Group_ID_21.FACT_EVENTS_IS f
    JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    JOIN Group_ID_21.DIM_TIME_IS d       ON d.time_key = f.time_key
    WHERE f.time_of_day_usable = 1 AND t.event_type_code = 'CR' AND f.is_repeat = 0 AND f.author_user_key <> -1
    GROUP BY f.author_user_key
),
m AS (SELECT 1 AS min_posts UNION ALL SELECT 10 UNION ALL SELECT 50),
s AS (
    SELECT m.min_posts, p.post_night, p.post_day,
           CAST(p.post_night AS FLOAT) / NULLIF(p.post_day, 0) AS post_score
    FROM m JOIN p ON p.post_night + p.post_day >= m.min_posts
)
SELECT DISTINCT 'N5' AS chk, min_posts,
       COUNT(*) OVER (PARTITION BY min_posts)                                                AS users,
       SUM(CASE WHEN post_day = 0 THEN 1 ELSE 0 END) OVER (PARTITION BY min_posts)          AS only_at_night,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY post_score) OVER (PARTITION BY min_posts) AS median_post_score,
       AVG(CASE WHEN post_score > 1 THEN 1.0 WHEN post_score IS NOT NULL THEN 0.0 END) OVER (PARTITION BY min_posts) AS share_more_at_night
FROM s
ORDER BY min_posts;
-- Expected: 1 post or more: 18,672 users, 4,181 only at night, median 0 (over half have no night post), 11.3% above 1
--           10 or more:      3,760 users,     19 only at night, median 0.535, 23.0% above 1
--           50 or more:      1,751 users,      4 only at night, median 0.543, 20.4% above 1
GO
