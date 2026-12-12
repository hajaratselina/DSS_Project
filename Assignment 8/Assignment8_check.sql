-- Assignment 8: Independent check of the SSIS packages NightDay_IS.dtsx and NightDay_python.dtsx

-- Recomputes the per-user counts with plain SQL and compares them with what the packages wrote

-- Read-only: only SELECTs. Schema v6: hours are US Eastern; night = 20:00-07:59 (DIM_TIME.day_night)
--
-- N1  totals per copy: users and the four counters (must equal the package's rows and column sums)
-- N2  posts counted against post_created (the same 890,277 posts as Assignment 7)
-- N3  edge cases: how many users get no score (empty score = no day events)
-- N4  overall night/day ratios, for the report
-- N5  post scores by minimum number of posts, for the report (the package itself keeps every user)

USE Group_ID_21_DB;
GO

-- N1. Totals per copy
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
GO

-- N2. Posts counted = posts created in Assignment 7
-- Every post created (post_created = 1) has a usable hour, so night + day posts must equal SUM(post_created)
SELECT 'N2' AS chk,
       SUM(CAST(f.post_created AS INT)) AS posts_created,                               
       SUM(CASE WHEN f.post_created = 1 AND f.time_of_day_usable = 1 THEN 1 ELSE 0 END) AS with_usable_hour 
FROM Group_ID_21.FACT_EVENTS_IS f;
GO

-- N5. Post scores by minimum number of posts (full table)
-- A user with 1 or 2 posts gets a score like 0, 0.5 or 1 from a single post; the report reads the scores
-- from a minimum number of posts on. Night-only posters have posts but no score (no day posts)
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
GO
