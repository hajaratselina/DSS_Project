-- Assignment 11 · Spot check by hand
-- A few authors recomputed one by one, every category of theirs, to compare with their rows
-- (same author_user_key) in results\trending_IS.csv and results\trending_trump_IS.csv.
-- The authors cover the cases: most posts, Trump (user 7), several posts but sd = 0,
-- most flopping posts, most reposts of Trump.
-- READ-ONLY: only SELECTs. For the sample, replace _IS with _python (4 table names).
USE Group_ID_21_DB;
GO

WITH posts AS (
    SELECT f.post_key, f.author_user_key, f.category_key,
           SUM(CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END) AS likes,
           SUM(CASE WHEN f.post_created = 1 THEN 1 ELSE 0 END)       AS created
    FROM Group_ID_21.FACT_EVENTS_IS f
    JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    WHERE f.author_user_key <> -1
    GROUP BY f.post_key, f.author_user_key, f.category_key
),
real_posts AS (SELECT * FROM posts WHERE created > 0),
authors AS (
    SELECT author_user_key, COUNT(*) AS author_posts,
           AVG(CAST(likes AS FLOAT)) AS author_mean, STDEVP(CAST(likes AS FLOAT)) AS author_sd
    FROM real_posts GROUP BY author_user_key
),
flagged AS (
    SELECT p.*, d.reposts_trump, a.author_posts, a.author_mean, a.author_sd,
           CASE WHEN a.author_sd > 0 AND p.likes >= a.author_mean + a.author_sd THEN 1 ELSE 0 END AS trending,
           CASE WHEN a.author_sd > 0 AND p.likes <= a.author_mean - a.author_sd THEN 1 ELSE 0 END AS flopping
    FROM real_posts p
    JOIN authors a ON a.author_user_key = p.author_user_key
    JOIN Group_ID_21.DIM_POST_IS d ON d.post_key = p.post_key
),
picked AS (
    SELECT TOP 1 author_user_key, 'most posts' AS why FROM authors ORDER BY author_posts DESC, author_user_key
    UNION ALL SELECT 7, 'Trump'
    UNION ALL SELECT TOP 1 author_user_key, 'several posts, sd = 0' FROM authors WHERE author_sd = 0 AND author_posts > 1 ORDER BY author_posts DESC, author_user_key
    UNION ALL SELECT TOP 1 author_user_key, 'most flopping posts' FROM flagged GROUP BY author_user_key ORDER BY SUM(flopping) DESC, author_user_key
    UNION ALL SELECT TOP 1 author_user_key, 'most reposts of Trump' FROM flagged WHERE reposts_trump = 1 GROUP BY author_user_key ORDER BY COUNT(*) DESC, author_user_key
),
rows_out AS (
    SELECT 'all posts' AS result_file, author_user_key, category_key, author_posts, author_mean, author_sd,
           COUNT(*) AS posts, SUM(trending) AS trending, SUM(flopping) AS flopping
    FROM flagged GROUP BY author_user_key, category_key, author_posts, author_mean, author_sd
    UNION ALL
    SELECT 'Trump file', author_user_key, category_key, author_posts, author_mean, author_sd,
           COUNT(*), SUM(trending), SUM(flopping)
    FROM flagged WHERE reposts_trump = 1 GROUP BY author_user_key, category_key, author_posts, author_mean, author_sd
)
SELECT pk.why, r.result_file, r.author_user_key, u.username, c.category_name,
       r.author_posts, r.author_mean, r.author_sd, r.posts, r.trending, r.flopping,
       CAST(ROUND(100.0 * r.trending / r.posts, 4) AS DECIMAL(18,4)) AS trending_pct,
       CAST(CASE WHEN r.trending + r.flopping = 0 THEN 0
                 ELSE ROUND(1.0 * (r.trending - r.flopping) / (r.trending + r.flopping), 4) END AS DECIMAL(18,4)) AS trending_factor
FROM rows_out r
JOIN picked pk ON pk.author_user_key = r.author_user_key
LEFT JOIN Group_ID_21.DIM_USER_IS u     ON u.user_key = r.author_user_key
LEFT JOIN Group_ID_21.DIM_CATEGORY_IS c ON c.category_key = r.category_key
ORDER BY pk.why, r.result_file, r.category_key;
GO