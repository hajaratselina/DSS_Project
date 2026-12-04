-- Assignment 11 · Independent check of the SSIS packages Trending_IS.dtsx and Trending_python.dtsx
-- Recomputes likes per post, each author's mean and population sd, the trending / flopping posts and the
-- per author-and-category statistics with plain SQL (the packages use no SQL beyond their source query),
-- and compares them with what the packages wrote:
--   results\trending_IS.csv, results\trending_trump_IS.csv, results\trending_python.csv, results\trending_trump_python.csv
-- READ-ONLY: only SELECTs. Schema v6.
--
-- N1  totals per copy and result file: rows, posts, trending, flopping   (must equal the rows written and the CSV column sums)
-- N2  posts counted against post_created                               (the same 890,277 posts as Assignments 7 and 8)
-- N3  edge cases: authors with one post, with sd = 0, with flopping impossible (mean < sd); factors 0, 1 and -1
-- N4  the Trump file for the report: reposts liked at all, trending and flopping
-- N5  dominant posts (D4a) among the reposts of Trump
--
-- Expected (Diandra's run of 3 Dec, after the A7 reload):
--                          rows    posts    trending  flopping
--   all posts    _IS     54,061  890,277    57,990     9,257      authors 18,672, of which sd = 0: 10,193
--   Trump file   _IS      6,503   32,813         1       260
--   all posts    _python  1,774    2,418        37        18      authors  1,127, of which sd = 0:  1,087
--   Trump file   _python     69       72         0         0
USE Group_ID_21_DB;
GO

WITH posts AS (          -- one row per post: author, category, likes (0 included), from both copies
    SELECT 'IS' AS copy, f.post_key, f.author_user_key, f.category_key,
           SUM(CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END) AS likes,
           SUM(CASE WHEN f.post_created = 1 THEN 1 ELSE 0 END)       AS created
    FROM Group_ID_21.FACT_EVENTS_IS f
    JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    WHERE f.author_user_key <> -1
    GROUP BY f.post_key, f.author_user_key, f.category_key
    UNION ALL
    SELECT 'python', f.post_key, f.author_user_key, f.category_key,
           SUM(CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END),
           SUM(CASE WHEN f.post_created = 1 THEN 1 ELSE 0 END)
    FROM Group_ID_21.FACT_EVENTS_python f
    JOIN Group_ID_21.DIM_EVENT_TYPE_python t ON t.event_type_key = f.event_type_key
    WHERE f.author_user_key <> -1
    GROUP BY f.post_key, f.author_user_key, f.category_key
),
real_posts AS (SELECT * FROM posts WHERE created > 0),          -- really created: each post once
authors AS (             -- each author's normal over all their posts
    SELECT copy, author_user_key, COUNT(*) AS n_posts,
           AVG(CAST(likes AS FLOAT)) AS mean, STDEVP(CAST(likes AS FLOAT)) AS sd
    FROM real_posts
    GROUP BY copy, author_user_key
),
flagged AS (
    SELECT p.copy, p.post_key, p.author_user_key, p.category_key, p.likes,
           COALESCE(di.reposts_trump, dp.reposts_trump) AS reposts_trump,
           COALESCE(di.dominant_post, dp.dominant_post) AS dominant_post,
           CASE WHEN a.sd > 0 AND p.likes >= a.mean + a.sd THEN 1 ELSE 0 END AS trending,
           CASE WHEN a.sd > 0 AND p.likes <= a.mean - a.sd THEN 1 ELSE 0 END AS flopping
    FROM real_posts p
    JOIN authors a ON a.copy = p.copy AND a.author_user_key = p.author_user_key
    LEFT JOIN Group_ID_21.DIM_POST_IS di     ON p.copy = 'IS'     AND di.post_key = p.post_key
    LEFT JOIN Group_ID_21.DIM_POST_python dp ON p.copy = 'python' AND dp.post_key = p.post_key
),
groups AS (              -- what the packages write: one row per author and category
    SELECT copy, 'all posts' AS result_file, author_user_key, category_key,
           COUNT(*) AS posts, SUM(trending) AS trending, SUM(flopping) AS flopping
    FROM flagged GROUP BY copy, author_user_key, category_key
    UNION ALL
    SELECT copy, 'Trump file', author_user_key, category_key, COUNT(*), SUM(trending), SUM(flopping)
    FROM flagged WHERE reposts_trump = 1 GROUP BY copy, author_user_key, category_key
)
-- ===== N1 (with N3's factor counts) =====
SELECT 'N1' AS chk, copy, result_file,
       COUNT(*) AS rows_written, SUM(posts) AS posts, SUM(trending) AS trending, SUM(flopping) AS flopping,
       SUM(CASE WHEN trending + flopping = 0 THEN 1 ELSE 0 END) AS rows_factor_0_none,     -- N3: no trending, no flopping
       SUM(CASE WHEN trending > 0 AND flopping = 0 THEN 1 ELSE 0 END) AS rows_factor_plus_1,
       SUM(CASE WHEN flopping > 0 AND trending = 0 THEN 1 ELSE 0 END) AS rows_factor_minus_1
FROM groups
GROUP BY copy, result_file
ORDER BY copy, result_file;
GO

-- ===== N2. Posts counted = post_created (Assignments 7 and 8) =====
SELECT 'N2' AS chk,
       (SELECT SUM(CAST(post_created AS INT)) FROM Group_ID_21.FACT_EVENTS_IS WHERE author_user_key <> -1)     AS post_created_IS,
       (SELECT SUM(CAST(post_created AS INT)) FROM Group_ID_21.FACT_EVENTS_python WHERE author_user_key <> -1) AS post_created_python;
-- expected 890,277 and 2,418, the posts of N1
GO

-- ===== N3. Edge cases of the authors =====
WITH posts AS (
    SELECT 'IS' AS copy, f.post_key, f.author_user_key,
           SUM(CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END) AS likes,
           SUM(CASE WHEN f.post_created = 1 THEN 1 ELSE 0 END)       AS created
    FROM Group_ID_21.FACT_EVENTS_IS f
    JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    WHERE f.author_user_key <> -1
    GROUP BY f.post_key, f.author_user_key
    UNION ALL
    SELECT 'python', f.post_key, f.author_user_key,
           SUM(CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END),
           SUM(CASE WHEN f.post_created = 1 THEN 1 ELSE 0 END)
    FROM Group_ID_21.FACT_EVENTS_python f
    JOIN Group_ID_21.DIM_EVENT_TYPE_python t ON t.event_type_key = f.event_type_key
    WHERE f.author_user_key <> -1
    GROUP BY f.post_key, f.author_user_key
),
authors AS (
    SELECT copy, author_user_key, COUNT(*) AS n_posts,
           AVG(CAST(likes AS FLOAT)) AS mean, STDEVP(CAST(likes AS FLOAT)) AS sd
    FROM posts WHERE created > 0
    GROUP BY copy, author_user_key
)
SELECT 'N3' AS chk, copy, COUNT(*) AS authors,
       SUM(CASE WHEN n_posts = 1 THEN 1 ELSE 0 END)                   AS one_post,
       SUM(CASE WHEN sd = 0 THEN 1 ELSE 0 END)                        AS sd_zero,            -- no trending or flopping possible
       SUM(CASE WHEN sd = 0 AND n_posts > 1 THEN 1 ELSE 0 END)        AS sd_zero_several_posts,
       SUM(CASE WHEN sd > 0 AND mean - sd < 0 THEN 1 ELSE 0 END)      AS flopping_impossible  -- threshold below 0 likes
FROM authors
GROUP BY copy
ORDER BY copy;
GO

-- ===== N4. The Trump file for the report (full table) =====
WITH posts AS (
    SELECT f.post_key, SUM(CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END) AS likes,
           SUM(CASE WHEN f.post_created = 1 THEN 1 ELSE 0 END) AS created
    FROM Group_ID_21.FACT_EVENTS_IS f
    JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    WHERE f.author_user_key <> -1
    GROUP BY f.post_key
)
SELECT 'N4' AS chk, d.reposts_trump, COUNT(*) AS posts,
       SUM(CASE WHEN p.likes = 0 THEN 1 ELSE 0 END) AS posts_with_0_likes,
       AVG(CAST(p.likes AS FLOAT)) AS mean_likes
FROM posts p JOIN Group_ID_21.DIM_POST_IS d ON d.post_key = p.post_key
WHERE p.created > 0
GROUP BY d.reposts_trump
ORDER BY d.reposts_trump;
-- reposts of Trump against all other posts: how often they are liked at all
GO

-- ===== N5. Dominant posts (D4a) among the reposts of Trump =====
SELECT 'N5' AS chk, p.post_key, p.reposts_trump,
       SUM(CASE WHEN f.post_created = 1 THEN 1 ELSE 0 END) AS created_events,
       COUNT(f.event_key) AS events
FROM Group_ID_21.DIM_POST_IS p
LEFT JOIN Group_ID_21.FACT_EVENTS_IS f ON f.post_key = p.post_key
WHERE p.dominant_post = 1
GROUP BY p.post_key, p.reposts_trump
ORDER BY p.post_key;
-- 3 Dec: none of the 32,813 reposts of Trump counted in the Trump file is a dominant post;
-- created_events shows whether the dominant rows have a creation event of their own on the server.
GO