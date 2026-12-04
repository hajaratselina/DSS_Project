-- Assignment 11 · Independent check of the SSIS packages Trending_IS.dtsx and Trending_python.dtsx
-- Recomputes the four result files of each copy with plain SQL and compares them with what the packages wrote:
--   results\trending_<copy>.csv          every post
--   results\trending_trump_<copy>.csv    the posts that repost Donald Trump (retruths and quotes of his posts, L-15)
--   results\trending_nc_<copy>.csv       the same without the retruths with copied counters (L-13)
--   results\trending_trump_nc_<copy>.csv
-- READ-ONLY: only SELECTs and temporary tables. Schema v6. Run the whole script in one window (C1 builds #a11_posts).
-- Based on Diandra's check of 3 Dec (N1-N5); rebuilt on 4 Dec for the quotes of Trump and the copied counters.
--
-- How Q11 is read (DECISIONS.md Q11, DECISION_LOG L-15):
--   a post = post_created = 1 (one per post, retruths included, L2); its likes = its LI events, 0 included
--   the author's normal = mean and population sd of likes over ALL the author's posts (in the _nc files: all but the
--   retruths with copied counters); trending: likes >= mean + sd; flopping: likes <= mean - sd; none when sd = 0
--   per author and category: trending_pct = 100 * trending / posts; trending_factor = (T - F) / (T + F), 0 when T + F = 0
--   repost of Trump = reposts_trump (a retruth of one of his own posts) OR a quote of one of his own posts (not of a
--   retruth of his), by someone else; Trump = user_id 27 (realDonaldTrump), as Assignment 4 uses for reposts_trump
--
-- C1  coverage per copy: posts, authors, reposts of Trump (retruths, quotes), retruths with copied counters
-- C2  the four files recomputed with AVG and STDEVP (the package uses exact integer sums instead): summary, then every row
-- C3  edge cases of the authors, for the report: one post, sd = 0, flopping impossible (mean - sd < 0)
-- C4  the Trump file for the report: how often retruths and quotes of Trump are liked at all
-- C5  the spot check: a few authors, every category of theirs (as Diandra's Assignment11_spot_check.sql)
USE Group_ID_21_DB;
GO

-- ===== C1. One row per post, per copy (kept in #a11_posts for C2-C5) =====
DROP TABLE IF EXISTS #a11_posts;
WITH ev AS (
    SELECT 'IS' AS copy, f.post_key, f.author_user_key, f.category_key,
           CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END AS likes, CAST(f.post_created AS INT) AS created
    FROM Group_ID_21.FACT_EVENTS_IS f
    JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    WHERE t.event_type_code = 'LI' OR f.post_created = 1
    UNION ALL
    SELECT 'python', f.post_key, f.author_user_key, f.category_key,
           CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END, CAST(f.post_created AS INT)
    FROM Group_ID_21.FACT_EVENTS_python f
    JOIN Group_ID_21.DIM_EVENT_TYPE_python t ON t.event_type_key = f.event_type_key
    WHERE t.event_type_code = 'LI' OR f.post_created = 1
),
posts AS (
    SELECT copy, post_key, author_user_key, category_key, SUM(likes) AS likes, SUM(created) AS created
    FROM ev GROUP BY copy, post_key, author_user_key, category_key
),
dims AS (   -- the post's flags and, for a quote, who wrote the quoted post (both copies share the keys, W14)
    SELECT 'IS' AS copy, p.post_key, CAST(p.has_copied_counters AS INT) AS copied, CAST(p.reposts_trump AS INT) AS retruth_trump,
           CASE WHEN qu.user_id = 27 AND q.post_kind <> 'retruth' AND au.user_id <> 27 THEN 1 ELSE 0 END AS quote_trump
    FROM Group_ID_21.DIM_POST_IS p
    JOIN Group_ID_21.DIM_USER_IS au      ON au.user_key = p.author_user_key
    LEFT JOIN Group_ID_21.DIM_POST_IS q  ON q.post_id = p.quoted_post_id
    LEFT JOIN Group_ID_21.DIM_USER_IS qu ON qu.user_key = q.author_user_key
    UNION ALL
    SELECT 'python', p.post_key, CAST(p.has_copied_counters AS INT), CAST(p.reposts_trump AS INT),
           CASE WHEN qu.user_id = 27 AND q.post_kind <> 'retruth' AND au.user_id <> 27 THEN 1 ELSE 0 END
    FROM Group_ID_21.DIM_POST_python p
    JOIN Group_ID_21.DIM_USER_python au      ON au.user_key = p.author_user_key
    LEFT JOIN Group_ID_21.DIM_POST_python q  ON q.post_id = p.quoted_post_id
    LEFT JOIN Group_ID_21.DIM_USER_python qu ON qu.user_key = q.author_user_key
)
SELECT p.copy, p.post_key, p.author_user_key, p.category_key, p.likes, d.copied, d.retruth_trump, d.quote_trump,
       CASE WHEN d.retruth_trump = 1 OR d.quote_trump = 1 THEN 1 ELSE 0 END AS trump_post
INTO #a11_posts
FROM posts p JOIN dims d ON d.copy = p.copy AND d.post_key = p.post_key
WHERE p.created > 0 AND p.author_user_key <> -1;

SELECT 'C1' AS chk, copy, COUNT(*) AS posts, COUNT(DISTINCT author_user_key) AS authors,   -- _IS: 890,277 posts, 18,672 authors
       SUM(trump_post) AS reposts_of_trump, SUM(retruth_trump) AS retruths_of_trump, SUM(quote_trump) AS quotes_of_trump,
       SUM(copied) AS posts_with_copied_counters, SUM(likes) AS likes                       -- _IS: 5,756 copied (L-13)
FROM #a11_posts GROUP BY copy ORDER BY copy;
GO

-- ===== C2. The four files, recomputed =====
DROP TABLE IF EXISTS #a11_rows;
WITH readings AS (            -- every post, and every post but the retruths with copied counters
    SELECT copy, '' AS reading, post_key, author_user_key, category_key, likes, trump_post FROM #a11_posts
    UNION ALL
    SELECT copy, '_nc', post_key, author_user_key, category_key, likes, trump_post FROM #a11_posts WHERE copied = 0
),
authors AS (
    SELECT copy, reading, author_user_key, COUNT(*) AS author_posts,
           AVG(CAST(likes AS FLOAT)) AS author_mean, STDEVP(CAST(likes AS FLOAT)) AS author_sd
    FROM readings GROUP BY copy, reading, author_user_key
),
flagged AS (
    SELECT r.*, a.author_posts, a.author_mean, a.author_sd,
           CASE WHEN a.author_sd > 0 AND r.likes >= a.author_mean + a.author_sd THEN 1 ELSE 0 END AS trending,
           CASE WHEN a.author_sd > 0 AND r.likes <= a.author_mean - a.author_sd THEN 1 ELSE 0 END AS flopping
    FROM readings r JOIN authors a ON a.copy = r.copy AND a.reading = r.reading AND a.author_user_key = r.author_user_key
),
files AS (
    SELECT copy, 'trending' + reading AS result_file, author_user_key, category_key, author_posts, author_mean, author_sd,
           COUNT(*) AS posts, SUM(trending) AS trending, SUM(flopping) AS flopping
    FROM flagged GROUP BY copy, reading, author_user_key, category_key, author_posts, author_mean, author_sd
    UNION ALL
    SELECT copy, 'trending_trump' + reading, author_user_key, category_key, author_posts, author_mean, author_sd,
           COUNT(*), SUM(trending), SUM(flopping)
    FROM flagged WHERE trump_post = 1
    GROUP BY copy, reading, author_user_key, category_key, author_posts, author_mean, author_sd
)
SELECT * INTO #a11_rows FROM files;

-- C2a. Summary per file: rows = the CSV's data rows; the sums must equal the CSV's column sums
SELECT 'C2a' AS chk, copy, result_file, COUNT(*) AS rows_written, COUNT(DISTINCT author_user_key) AS authors,
       SUM(posts) AS posts, SUM(trending) AS trending, SUM(flopping) AS flopping,
       SUM(CASE WHEN trending + flopping = 0 THEN 1 ELSE 0 END) AS rows_factor_0,
       SUM(CASE WHEN trending > 0 AND flopping = 0 THEN 1 ELSE 0 END) AS rows_factor_plus_1,
       SUM(CASE WHEN flopping > 0 AND trending = 0 THEN 1 ELSE 0 END) AS rows_factor_minus_1
FROM #a11_rows GROUP BY copy, result_file ORDER BY copy, result_file;

-- C2b. Every row, in the CSV's order and with its columns (one result grid per file: filter result_file and copy)
SELECT r.copy, r.result_file, r.author_user_key, u.username, u.follower_count, r.category_key, c.category_code, c.category_name,
       r.author_posts, CAST(ROUND(r.author_mean, 4) AS DECIMAL(18, 4)) AS author_mean, CAST(ROUND(r.author_sd, 4) AS DECIMAL(18, 4)) AS author_sd,
       r.posts, r.trending, r.flopping,
       CAST(ROUND(100.0 * r.trending / r.posts, 4) AS DECIMAL(18, 4)) AS trending_pct,
       CAST(CASE WHEN r.trending + r.flopping = 0 THEN 0
                 ELSE ROUND(1.0 * (r.trending - r.flopping) / (r.trending + r.flopping), 4) END AS DECIMAL(18, 4)) AS trending_factor
FROM #a11_rows r
JOIN Group_ID_21.DIM_USER_IS u     ON u.user_key = r.author_user_key
JOIN Group_ID_21.DIM_CATEGORY_IS c ON c.category_key = r.category_key
ORDER BY r.copy, r.result_file, r.author_user_key, r.category_key;
GO

-- ===== C3. Edge cases of the authors (full table, both readings), for the report =====
WITH readings AS (
    SELECT '' AS reading, author_user_key, likes FROM #a11_posts WHERE copy = 'IS'
    UNION ALL
    SELECT '_nc', author_user_key, likes FROM #a11_posts WHERE copy = 'IS' AND copied = 0
),
authors AS (
    SELECT reading, author_user_key, COUNT(*) AS n_posts, AVG(CAST(likes AS FLOAT)) AS mean, STDEVP(CAST(likes AS FLOAT)) AS sd
    FROM readings GROUP BY reading, author_user_key
)
SELECT 'C3' AS chk, reading, COUNT(*) AS authors,
       SUM(CASE WHEN n_posts = 1 THEN 1 ELSE 0 END)                    AS one_post,              -- sd = 0: no trending, no flopping
       SUM(CASE WHEN sd = 0 THEN 1 ELSE 0 END)                         AS sd_zero,
       SUM(CASE WHEN sd = 0 AND n_posts > 1 THEN 1 ELSE 0 END)         AS sd_zero_several_posts, -- every post equally liked (mostly 0)
       SUM(CASE WHEN sd > 0 AND mean - sd < 0 THEN 1 ELSE 0 END)       AS flopping_impossible,   -- the threshold is below 0 likes
       SUM(CASE WHEN sd > 0 AND mean - sd >= 0 THEN 1 ELSE 0 END)      AS both_possible
FROM authors GROUP BY reading ORDER BY reading;
GO

-- ===== C4. The Trump file for the report: retruths and quotes of Trump, liked or not (full table) =====
SELECT 'C4' AS chk,
       CASE WHEN retruth_trump = 1 THEN 'retruth of Trump' WHEN quote_trump = 1 THEN 'quote of Trump' ELSE 'other post' END AS kind,
       COUNT(*) AS posts, SUM(copied) AS with_copied_counters,
       SUM(CASE WHEN likes = 0 THEN 1 ELSE 0 END) AS posts_with_0_likes,
       CAST(AVG(CAST(likes AS FLOAT)) AS DECIMAL(18, 2)) AS mean_likes
FROM #a11_posts WHERE copy = 'IS'
GROUP BY CASE WHEN retruth_trump = 1 THEN 'retruth of Trump' WHEN quote_trump = 1 THEN 'quote of Trump' ELSE 'other post' END
ORDER BY kind;
-- A retruth is not liked itself (L-13): only a retruth with copied counters can have likes, so a retruth of Trump is
-- flopping when its author's posts are usually liked, and is almost never trending. Quotes have likes of their own.
GO

-- ===== C5. Spot check: a few authors, every category, every file (full table) =====
-- Compare with the rows of the same author_user_key in the four _IS files.
WITH picked AS (
    SELECT TOP 1 author_user_key, 'most posts' AS why FROM #a11_posts WHERE copy = 'IS'
        GROUP BY author_user_key ORDER BY COUNT(*) DESC, author_user_key
    UNION ALL
    SELECT u.user_key, 'Trump' FROM Group_ID_21.DIM_USER_IS u WHERE u.user_id = 27
    UNION ALL
    SELECT TOP 1 author_user_key, 'most flopping posts' FROM #a11_rows WHERE copy = 'IS' AND result_file = 'trending'
        GROUP BY author_user_key ORDER BY SUM(flopping) DESC, author_user_key
    UNION ALL
    SELECT TOP 1 author_user_key, 'most reposts of Trump' FROM #a11_posts WHERE copy = 'IS' AND trump_post = 1
        GROUP BY author_user_key ORDER BY COUNT(*) DESC, author_user_key
    UNION ALL
    SELECT TOP 1 author_user_key, 'most quotes of Trump' FROM #a11_posts WHERE copy = 'IS' AND quote_trump = 1
        GROUP BY author_user_key ORDER BY COUNT(*) DESC, author_user_key
)
SELECT pk.why, r.result_file, r.author_user_key, r.category_key, r.author_posts,
       CAST(ROUND(r.author_mean, 4) AS DECIMAL(18, 4)) AS author_mean, CAST(ROUND(r.author_sd, 4) AS DECIMAL(18, 4)) AS author_sd,
       r.posts, r.trending, r.flopping
FROM #a11_rows r JOIN picked pk ON pk.author_user_key = r.author_user_key
WHERE r.copy = 'IS'
ORDER BY pk.why, r.result_file, r.category_key;
GO

DROP TABLE IF EXISTS #a11_rows;
DROP TABLE IF EXISTS #a11_posts;
GO
