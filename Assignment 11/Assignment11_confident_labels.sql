-- Assignments 9-11 · Do the per-category results hold on the confident labels only?
-- The sensitivity check promised by assumption check C7 (Assignment 7) and DECISIONS.md (notes for the report):
-- every per-category result of Assignments 9, 10 and 11, recomputed without the posts whose category label has LOW
-- confidence, beside the result on all posts. READ-ONLY: only SELECTs and one temporary table. Full table (_IS) only.
--
-- Which posts are "confident" (DECISION_LOG L-16):
--   category_confidence 'high' or 'medium' (the labels of topics 1-11 that the rules or the classifier gave with confidence);
--   no confidence at all (NULL): Reactions, Other and No text. Their labels are not guesses but definitions
--   (Reactions = three words or fewer and no topic; No text = no text; Other = no topic found), so they stay.
--   Left out: category_confidence = 'low' (40,387 of the 929,591 posts in the warehouse, 4.3%, from 0.9% of Community to 15.9% of Foreign affairs; C7 of Assignment 7).
--
-- C1  posts per category and confidence level, and the share left out
-- C2  Assignment 9 at the last month (October 2024): likes with a known date / posts, all and confident
-- C3  Assignment 10: likes per post / likes per post of all other categories (pooled), all and confident,
--     also without the retruths with copied counters (L-13)
-- C4  Assignment 11: share of trending and flopping posts per category, all and confident (each author's normal
--     stays over all their posts: a low-confidence label changes the post's category, not its likes)
-- Every result gives the category's rank in both readings: the question is whether the leading categories hold.
USE Group_ID_21_DB;
GO

DROP TABLE IF EXISTS #cl_posts;
WITH ev AS (
    SELECT f.post_key, f.author_user_key, f.category_key,
           CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END                         AS li,
           CASE WHEN t.event_type_code = 'LI' AND f.date_usable = 1 THEN 1 ELSE 0 END   AS li_known,
           CAST(f.post_created AS INT)                                                  AS created
    FROM Group_ID_21.FACT_EVENTS_IS f
    JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    WHERE (t.event_type_code = 'LI' OR f.post_created = 1) AND f.category_key <> -1
)
SELECT e.post_key, e.author_user_key, e.category_key,
       SUM(e.li) AS likes, SUM(e.li_known) AS likes_known, SUM(e.created) AS created,
       CAST(p.has_copied_counters AS INT) AS copied,
       COALESCE(p.category_confidence, 'none') AS confidence,
       CASE WHEN p.category_confidence = 'low' THEN 0 ELSE 1 END AS confident
INTO #cl_posts
FROM ev e
JOIN Group_ID_21.DIM_POST_IS p ON p.post_key = e.post_key
GROUP BY e.post_key, e.author_user_key, e.category_key, p.has_copied_counters, p.category_confidence;
GO

-- ===== C1. Posts per category and confidence level =====
SELECT 'C1' AS chk, c.category_code,
       SUM(CASE WHEN x.confidence = 'high'   THEN 1 ELSE 0 END) AS high,
       SUM(CASE WHEN x.confidence = 'medium' THEN 1 ELSE 0 END) AS medium,
       SUM(CASE WHEN x.confidence = 'low'    THEN 1 ELSE 0 END) AS low,
       SUM(CASE WHEN x.confidence = 'none'   THEN 1 ELSE 0 END) AS no_confidence,
       COUNT(*) AS posts,
       CAST(100.0 * SUM(1 - x.confident) / COUNT(*) AS DECIMAL(5, 1)) AS pct_left_out
FROM #cl_posts x JOIN Group_ID_21.DIM_CATEGORY_IS c ON c.category_key = x.category_key
WHERE x.created > 0
GROUP BY c.category_key, c.category_code
ORDER BY c.category_key;
-- Total: 890,277 posts on the server (Assignments 7-11).
GO

-- ===== C2. Assignment 9 at October 2024: cumulative likes (known dates) / posts =====
WITH per_cat AS (
    SELECT category_key,
           SUM(likes_known) AS likes, SUM(created) AS posts,
           SUM(likes_known * confident) AS likes_c, SUM(created * confident) AS posts_c
    FROM #cl_posts GROUP BY category_key
),
r AS (
    SELECT category_key, posts, posts_c,
           1.0 * likes / NULLIF(posts, 0) AS ratio, 1.0 * likes_c / NULLIF(posts_c, 0) AS ratio_c
    FROM per_cat
)
SELECT 'C2' AS chk, c.category_code, r.posts, r.posts_c,
       CAST(r.ratio AS DECIMAL(18, 2)) AS a9_oct2024_all, CAST(r.ratio_c AS DECIMAL(18, 2)) AS a9_oct2024_confident,
       RANK() OVER (ORDER BY r.ratio DESC) AS rank_all, RANK() OVER (ORDER BY r.ratio_c DESC) AS rank_confident
FROM r JOIN Group_ID_21.DIM_CATEGORY_IS c ON c.category_key = r.category_key
ORDER BY rank_all;
-- All posts: must equal Assignment 9's October 2024 row of cumulative_likes_IS.csv (No text 252.9 ... Reactions 11.1).
GO

-- ===== C3. Assignment 10: likes per post against all other categories (pooled) =====
WITH per_cat AS (
    SELECT category_key,
           CAST(SUM(likes) AS FLOAT) AS l, CAST(SUM(created) AS FLOAT) AS p,
           CAST(SUM(likes * confident) AS FLOAT) AS lc, CAST(SUM(created * confident) AS FLOAT) AS pc,
           CAST(SUM(likes * confident * (1 - copied)) AS FLOAT) AS lcn, CAST(SUM(created * confident * (1 - copied)) AS FLOAT) AS pcn
    FROM #cl_posts GROUP BY category_key
),
w AS (
    SELECT *, SUM(l) OVER () AS tl, SUM(p) OVER () AS tp, SUM(lc) OVER () AS tlc, SUM(pc) OVER () AS tpc,
           SUM(lcn) OVER () AS tlcn, SUM(pcn) OVER () AS tpcn
    FROM per_cat
),
r AS (
    SELECT category_key,
           (l / p) / ((tl - l) / (tp - p))             AS ratio,
           (lc / pc) / ((tlc - lc) / (tpc - pc))       AS ratio_c,
           (lcn / pcn) / ((tlcn - lcn) / (tpcn - pcn)) AS ratio_c_nc
    FROM w
)
SELECT 'C3' AS chk, c.category_code,
       CAST(r.ratio AS DECIMAL(18, 4)) AS a10_ratio_all, CAST(r.ratio_c AS DECIMAL(18, 4)) AS a10_ratio_confident,
       CAST(r.ratio_c_nc AS DECIMAL(18, 4)) AS a10_ratio_confident_without_copied,
       RANK() OVER (ORDER BY r.ratio DESC) AS rank_all, RANK() OVER (ORDER BY r.ratio_c DESC) AS rank_confident,
       RANK() OVER (ORDER BY r.ratio_c_nc DESC) AS rank_confident_nc
FROM r JOIN Group_ID_21.DIM_CATEGORY_IS c ON c.category_key = r.category_key
ORDER BY rank_all;
-- All posts: must equal the ratio column of Assignment 10's category_average_IS.csv (Election 2.1328 ... Reactions 0.3513).
GO

-- ===== C4. Assignment 11: share of trending and flopping posts per category =====
WITH posts AS (
    SELECT * FROM #cl_posts WHERE created > 0 AND author_user_key <> -1
),
authors AS (
    SELECT author_user_key, AVG(CAST(likes AS FLOAT)) AS mean, STDEVP(CAST(likes AS FLOAT)) AS sd
    FROM posts GROUP BY author_user_key
),
flagged AS (
    SELECT p.category_key, p.confident,
           CASE WHEN a.sd > 0 AND p.likes >= a.mean + a.sd THEN 1 ELSE 0 END AS trending,
           CASE WHEN a.sd > 0 AND p.likes <= a.mean - a.sd THEN 1 ELSE 0 END AS flopping
    FROM posts p JOIN authors a ON a.author_user_key = p.author_user_key
),
r AS (
    SELECT category_key,
           100.0 * SUM(trending) / COUNT(*)                                        AS trend_pct,
           100.0 * SUM(trending * confident) / NULLIF(SUM(confident), 0)          AS trend_pct_c,
           100.0 * SUM(flopping) / COUNT(*)                                        AS flop_pct,
           100.0 * SUM(flopping * confident) / NULLIF(SUM(confident), 0)          AS flop_pct_c
    FROM flagged GROUP BY category_key
)
SELECT 'C4' AS chk, c.category_code,
       CAST(r.trend_pct AS DECIMAL(5, 1)) AS a11_trending_pct_all, CAST(r.trend_pct_c AS DECIMAL(5, 1)) AS a11_trending_pct_confident,
       CAST(r.flop_pct AS DECIMAL(5, 1)) AS a11_flopping_pct_all, CAST(r.flop_pct_c AS DECIMAL(5, 1)) AS a11_flopping_pct_confident,
       RANK() OVER (ORDER BY r.trend_pct DESC) AS rank_all, RANK() OVER (ORDER BY r.trend_pct_c DESC) AS rank_confident
FROM r JOIN Group_ID_21.DIM_CATEGORY_IS c ON c.category_key = r.category_key
ORDER BY rank_all;
-- All posts: must equal the per-category shares of Assignment 11's trending_IS.csv (No text 15.5%, Campaign 10.8% ... Reactions 3.8%).
GO

DROP TABLE IF EXISTS #cl_posts;
GO
