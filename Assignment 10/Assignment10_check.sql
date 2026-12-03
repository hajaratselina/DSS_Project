-- Assignment 10 · Independent check of the SSIS packages CategoryAverage_IS.dtsx and CategoryAverage_python.dtsx
-- Recomputes the result with plain SQL and compares it with what the packages wrote
-- (results\category_average_IS.csv, results\category_average_python.csv).
-- READ-ONLY: only SELECTs (and one temporary table). Schema v6.
--
-- How Q10 is read (DECISIONS.md Q10, DECISION_LOG L-14):
--   likes(c) = LI events on c's posts, every date (the question has no time), repeats counted as given (D3, D4b)
--   posts(c) = c's posts created (post_created = 1, retruths included, L2); a post with no like counts with 0
--   avg(c) = likes(c) / posts(c);  avg(others) = (sum of the other categories' likes) / (sum of their posts)
--   ratio(c) = avg(c) / avg(others);  the _nc columns: the same without the posts with has_copied_counters = 1 (L-13)
--
-- C1  coverage per copy: likes, posts, and the events that cannot enter the result
-- C2  the whole result recomputed with GROUP BY and SUM(...) OVER () -> every row must equal the package's CSV
-- C3  spot check without window functions: three categories, each against the rest counted with a NOT EQUAL
-- C4  for the report: other readings (the mean of the other categories' averages; known dates only, as Assignment 9;
--     without the dominant posts only; without repeated likes; only likes on posts created on the server)
-- C5  for the report: how the likes are spread over the posts of each category (posts with 0 likes, median, maximum)
USE Group_ID_21_DB;
GO

-- ===== C1. Coverage per copy =====
SELECT 'C1' AS chk, x.copy,
       SUM(CASE WHEN x.code = 'LI' THEN 1 ELSE 0 END)                               AS likes_all,        -- _IS: every LI event (25,345,226)
       SUM(CASE WHEN x.code = 'LI' AND x.category_key = -1 THEN 1 ELSE 0 END)       AS likes_unknown_category,  -- expected 0
       SUM(CASE WHEN x.code = 'LI' AND x.date_usable = 0 THEN 1 ELSE 0 END)         AS likes_unknown_date,      -- kept here (Assignment 9 left them out)
       SUM(CASE WHEN x.code = 'LI' AND x.is_repeat = 1 THEN 1 ELSE 0 END)           AS likes_repeated,          -- kept (D3)
       SUM(CAST(x.post_created AS INT))                                              AS posts_all,        -- _IS: 890,277 (Assignment 7)
       SUM(CASE WHEN x.post_created = 1 AND x.category_key = -1 THEN 1 ELSE 0 END)  AS posts_unknown_category   -- expected 0
FROM (
    SELECT 'IS' AS copy, t.event_type_code AS code, f.category_key, f.date_usable, f.is_repeat, f.post_created
    FROM Group_ID_21.FACT_EVENTS_IS f
    JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    UNION ALL
    SELECT 'python', t.event_type_code, f.category_key, f.date_usable, f.is_repeat, f.post_created
    FROM Group_ID_21.FACT_EVENTS_python f
    JOIN Group_ID_21.DIM_EVENT_TYPE_python t ON t.event_type_key = f.event_type_key
) x
GROUP BY x.copy
ORDER BY x.copy;
-- In C2a, likes and posts of all categories must add up to likes_all and posts_all.
GO

-- ===== C2. The result, recomputed with GROUP BY and SUM(...) OVER () =====
-- per_cat: likes and posts per category, with and without the copied counters.
-- The totals of all categories come from SUM(...) OVER () (DSS I lesson 16, a window over the whole result);
-- the other categories are the totals minus the category itself. Kept in #a10 for C2a and C2b: run C2 as one batch.
DROP TABLE IF EXISTS #a10;
WITH ev AS (
    SELECT 'IS' AS copy, f.category_key,
           CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END AS likes,
           CAST(f.post_created AS INT) AS posts,
           CAST(p.has_copied_counters AS INT) AS copied
    FROM Group_ID_21.FACT_EVENTS_IS f
    JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    JOIN Group_ID_21.DIM_POST_IS p       ON p.post_key = f.post_key
    WHERE (t.event_type_code = 'LI' OR f.post_created = 1) AND f.category_key <> -1
    UNION ALL
    SELECT 'python', f.category_key,
           CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END,
           CAST(f.post_created AS INT),
           CAST(p.has_copied_counters AS INT)
    FROM Group_ID_21.FACT_EVENTS_python f
    JOIN Group_ID_21.DIM_EVENT_TYPE_python t ON t.event_type_key = f.event_type_key
    JOIN Group_ID_21.DIM_POST_python p       ON p.post_key = f.post_key
    WHERE (t.event_type_code = 'LI' OR f.post_created = 1) AND f.category_key <> -1
),
per_cat AS (
    SELECT copy, category_key,
           CAST(SUM(likes) AS BIGINT)                                  AS likes,
           CAST(SUM(posts) AS BIGINT)                                  AS posts,
           CAST(SUM(CASE WHEN copied = 0 THEN likes ELSE 0 END) AS BIGINT) AS likes_nc,
           CAST(SUM(CASE WHEN copied = 0 THEN posts ELSE 0 END) AS BIGINT) AS posts_nc
    FROM ev GROUP BY copy, category_key
)
SELECT copy, category_key, likes, posts, likes_nc, posts_nc,
       SUM(posts)    OVER (PARTITION BY copy) - posts    AS other_posts,
       SUM(likes)    OVER (PARTITION BY copy) - likes    AS other_likes,
       SUM(posts_nc) OVER (PARTITION BY copy) - posts_nc AS other_posts_nc,
       SUM(likes_nc) OVER (PARTITION BY copy) - likes_nc AS other_likes_nc
INTO #a10
FROM per_cat;

-- C2a. Summary per copy: categories = the CSV's data rows; the totals must match C1
SELECT 'C2a' AS chk, copy, COUNT(*) AS result_rows, SUM(likes) AS likes, SUM(posts) AS posts,
       SUM(likes_nc) AS likes_without_copied, SUM(posts_nc) AS posts_without_copied,
       SUM(CASE WHEN posts = 0 THEN 1 ELSE 0 END) AS rows_without_average
FROM #a10 GROUP BY copy ORDER BY copy;

-- C2b. Every row, in the CSV's order and with its columns (compare with results\category_average_IS.csv / _python.csv).
-- The ratio is computed from the counts, not from the rounded averages, as in the package.
SELECT a.copy, a.category_key, c.category_code, c.category_name,
       a.posts, a.likes,
       CAST(ROUND(CAST(a.likes AS DECIMAL(38, 10)) / NULLIF(a.posts, 0), 4) AS DECIMAL(18, 4))             AS avg_likes,
       a.other_posts, a.other_likes,
       CAST(ROUND(CAST(a.other_likes AS DECIMAL(38, 10)) / NULLIF(a.other_posts, 0), 4) AS DECIMAL(18, 4)) AS avg_likes_others,
       CAST(ROUND(CAST(a.likes AS DECIMAL(38, 6)) * a.other_posts
                  / NULLIF(CAST(a.posts AS DECIMAL(38, 6)) * a.other_likes, 0), 4) AS DECIMAL(18, 4))      AS ratio,
       a.posts_nc, a.likes_nc,
       CAST(ROUND(CAST(a.likes_nc AS DECIMAL(38, 10)) / NULLIF(a.posts_nc, 0), 4) AS DECIMAL(18, 4))       AS avg_likes_nc,
       a.other_posts_nc, a.other_likes_nc,
       CAST(ROUND(CAST(a.other_likes_nc AS DECIMAL(38, 10)) / NULLIF(a.other_posts_nc, 0), 4) AS DECIMAL(18, 4)) AS avg_likes_others_nc,
       CAST(ROUND(CAST(a.likes_nc AS DECIMAL(38, 6)) * a.other_posts_nc
                  / NULLIF(CAST(a.posts_nc AS DECIMAL(38, 6)) * a.other_likes_nc, 0), 4) AS DECIMAL(18, 4)) AS ratio_nc
FROM #a10 a
JOIN Group_ID_21.DIM_CATEGORY_IS c ON c.category_key = a.category_key
ORDER BY a.copy, a.category_key;
GO

-- ===== C3. Spot check on the full table, without window functions and without the temporary table =====
-- For COVID, Media and Reactions: the category's figures, and the other categories counted directly with <>.
-- Compare with the rows covid, media, react of category_average_IS.csv.
SELECT 'C3' AS chk, c.category_code,
       (SELECT COUNT(*) FROM Group_ID_21.FACT_EVENTS_IS f JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
         WHERE t.event_type_code = 'LI' AND f.category_key = c.category_key)                          AS likes,
       (SELECT COUNT(*) FROM Group_ID_21.FACT_EVENTS_IS f
         WHERE f.post_created = 1 AND f.category_key = c.category_key)                                AS posts,
       (SELECT COUNT(*) FROM Group_ID_21.FACT_EVENTS_IS f JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
         WHERE t.event_type_code = 'LI' AND f.category_key <> c.category_key AND f.category_key <> -1) AS other_likes,
       (SELECT COUNT(*) FROM Group_ID_21.FACT_EVENTS_IS f
         WHERE f.post_created = 1 AND f.category_key <> c.category_key AND f.category_key <> -1)      AS other_posts
FROM Group_ID_21.DIM_CATEGORY_IS c
WHERE c.category_code IN ('covid', 'media', 'react')
ORDER BY c.category_code;
GO

-- ===== C4. Other readings, for the report (full table; the CSV keeps the Q10 reading) =====
-- a_q10            the result: pooled average of the other categories (all their likes / all their posts)
-- b_mean_of_others the category's average / the plain mean of the other 13 categories' averages
--                  (every category weighs the same, however many posts it has)
-- c_known_dates    likes with a known date only, as Assignment 9 in October 2024
-- d_no_dominant    without the dominant posts only (dominant_post = 1: the eight retruth rows on the server; the old D4a comparison, L-13)
-- e_no_repeats     without repeated likes (is_repeat = 1)
-- f_created_posts  only likes on posts whose creation is in the fact table (the denominator's posts)
WITH ev AS (
    SELECT f.category_key, f.post_key,
           CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END AS likes,
           CAST(f.post_created AS INT) AS posts,
           f.date_usable, f.is_repeat, f.dominant_post
    FROM Group_ID_21.FACT_EVENTS_IS f
    JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    WHERE (t.event_type_code = 'LI' OR f.post_created = 1) AND f.category_key <> -1
),
created AS (SELECT DISTINCT post_key FROM ev WHERE posts = 1),
per_cat AS (
    SELECT e.category_key,
           CAST(SUM(e.likes) AS FLOAT)                                                     AS likes,
           CAST(SUM(e.posts) AS FLOAT)                                                     AS posts,
           CAST(SUM(CASE WHEN e.date_usable = 1 THEN e.likes ELSE 0 END) AS FLOAT)         AS likes_known,
           CAST(SUM(CASE WHEN e.dominant_post = 0 THEN e.likes ELSE 0 END) AS FLOAT)       AS likes_nd,
           CAST(SUM(CASE WHEN e.dominant_post = 0 THEN e.posts ELSE 0 END) AS FLOAT)       AS posts_nd,
           CAST(SUM(CASE WHEN e.is_repeat = 0 THEN e.likes ELSE 0 END) AS FLOAT)           AS likes_nr,
           CAST(SUM(CASE WHEN cr.post_key IS NOT NULL THEN e.likes ELSE 0 END) AS FLOAT)   AS likes_cp
    FROM ev e LEFT JOIN created cr ON cr.post_key = e.post_key
    GROUP BY e.category_key
),
w AS (
    SELECT p.*, p.likes / NULLIF(p.posts, 0) AS avg_c,
           SUM(likes) OVER () AS t_likes, SUM(posts) OVER () AS t_posts,
           SUM(likes_known) OVER () AS t_known, SUM(likes_nd) OVER () AS t_nd, SUM(posts_nd) OVER () AS t_pnd,
           SUM(likes_nr) OVER () AS t_nr, SUM(likes_cp) OVER () AS t_cp,
           SUM(p.likes / NULLIF(p.posts, 0)) OVER () AS sum_avg, COUNT(*) OVER () AS n
    FROM per_cat p
)
SELECT 'C4' AS chk, c.category_code,
       CAST(avg_c AS DECIMAL(18, 2))                                                                         AS avg_likes,
       CAST(avg_c / ((t_likes - likes) / NULLIF(t_posts - posts, 0)) AS DECIMAL(18, 4))                      AS a_q10,
       CAST(avg_c / ((sum_avg - avg_c) / (n - 1)) AS DECIMAL(18, 4))                                         AS b_mean_of_others,
       CAST((likes_known / posts) / ((t_known - likes_known) / NULLIF(t_posts - posts, 0)) AS DECIMAL(18, 4)) AS c_known_dates,
       CAST((likes_nd / posts_nd) / ((t_nd - likes_nd) / NULLIF(t_pnd - posts_nd, 0)) AS DECIMAL(18, 4))     AS d_no_dominant,
       CAST((likes_nr / posts) / ((t_nr - likes_nr) / NULLIF(t_posts - posts, 0)) AS DECIMAL(18, 4))         AS e_no_repeats,
       CAST((likes_cp / posts) / ((t_cp - likes_cp) / NULLIF(t_posts - posts, 0)) AS DECIMAL(18, 4))         AS f_created_posts,
       CAST(100.0 * (likes - likes_nr) / NULLIF(likes, 0) AS DECIMAL(5, 1))                                  AS pct_likes_repeated,
       CAST(100.0 * (likes - likes_cp) / NULLIF(likes, 0) AS DECIMAL(5, 1))                                  AS pct_likes_on_posts_not_created
FROM w
JOIN Group_ID_21.DIM_CATEGORY_IS c ON c.category_key = w.category_key
ORDER BY a_q10 DESC;
GO

-- ===== C5. How the likes are spread over each category's posts (full table, for the report) =====
-- likes per post = LI events on the post; every post created counts, also with 0 likes.
-- An average can be pulled up by a few very popular posts: the median and the maximum show whether it is.
WITH posts AS (
    SELECT f.post_key, f.category_key FROM Group_ID_21.FACT_EVENTS_IS f
    WHERE f.post_created = 1 AND f.category_key <> -1
),
likes AS (
    SELECT f.post_key, COUNT(*) AS likes
    FROM Group_ID_21.FACT_EVENTS_IS f
    JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    WHERE t.event_type_code = 'LI'
    GROUP BY f.post_key
),
per_post AS (
    SELECT p.category_key, p.post_key, CAST(COALESCE(l.likes, 0) AS FLOAT) AS likes,
           CAST(dp.has_copied_counters AS INT) AS copied
    FROM posts p
    LEFT JOIN likes l ON l.post_key = p.post_key
    JOIN Group_ID_21.DIM_POST_IS dp ON dp.post_key = p.post_key
)
SELECT DISTINCT 'C5' AS chk, c.category_code,
       COUNT(*) OVER (PARTITION BY pp.category_key)                                                    AS posts,
       CAST(100.0 * SUM(CASE WHEN pp.likes = 0 THEN 1 ELSE 0 END) OVER (PARTITION BY pp.category_key)
            / COUNT(*) OVER (PARTITION BY pp.category_key) AS DECIMAL(5, 1))                           AS pct_posts_with_0_likes,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY pp.likes) OVER (PARTITION BY pp.category_key)       AS median_likes,
       PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY pp.likes) OVER (PARTITION BY pp.category_key)       AS p90_likes,
       MAX(pp.likes) OVER (PARTITION BY pp.category_key)                                               AS max_likes,
       CAST(AVG(pp.likes) OVER (PARTITION BY pp.category_key) AS DECIMAL(18, 2))                       AS avg_likes_on_created_posts
FROM per_post pp
JOIN Group_ID_21.DIM_CATEGORY_IS c ON c.category_key = pp.category_key
ORDER BY avg_likes_on_created_posts DESC;
GO

DROP TABLE IF EXISTS #a10;
GO
