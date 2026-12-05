-- Assignment 13 · Independent check of the SSIS packages Concentration_IS.dtsx and Concentration_python.dtsx
-- Recomputes results\concentration_<copy>.csv with plain SQL (ROW_NUMBER, which SSIS lacks) and compares it with
-- what the packages wrote. READ-ONLY: only SELECTs and temporary tables. Schema v6. Run the whole script in one window.
--
-- How Q13 is read (DECISIONS.md Q13, DECISION_LOG L-19; Leslie's question):
--   post = post_created = 1 (one per post, retruths included, L2); its likes, retruths and replies = its LI, RET and
--   REP events, every date, repeats counted (D3, D4b); engagement = likes + retruths + replies
--   readings: all posts · without the retruths with copied counters (L-13) · without repeated events (is_repeat = 0,
--   D4b) · the posts of the 2022 scrape · the posts of the 2024 scrape (their counters are on another scale, F15)
--   top x% = the ceiling(posts * x / 100) posts with the highest value of that measure; ties do not change the sum
--   shares in %, rounded to 4 decimals
--
-- C1  coverage: posts and events per copy
-- C2  the file recomputed: a) summary per copy  b) every row, in the order of the file
-- C3  for the report: the reading on DIM_POST's counters (Leslie's first version) and why it differs
-- C4  for the report: the 20 posts with the most engagement (full table)
USE Group_ID_21_DB;
GO

-- ===== C1. Posts with their likes, retruths and replies (kept in #a13_posts) =====
DROP TABLE IF EXISTS #a13_posts;
SELECT 'IS' AS copy, f.post_key,
       SUM(CASE WHEN t.event_type_code = 'LI'  THEN 1 ELSE 0 END) AS likes,
       SUM(CASE WHEN t.event_type_code = 'RET' THEN 1 ELSE 0 END) AS retruths,
       SUM(CASE WHEN t.event_type_code = 'REP' THEN 1 ELSE 0 END) AS replies,
       SUM(CASE WHEN t.event_type_code = 'LI'  AND f.is_repeat = 0 THEN 1 ELSE 0 END) AS likes_nr,
       SUM(CASE WHEN t.event_type_code = 'RET' AND f.is_repeat = 0 THEN 1 ELSE 0 END) AS retruths_nr,
       SUM(CASE WHEN t.event_type_code = 'REP' AND f.is_repeat = 0 THEN 1 ELSE 0 END) AS replies_nr,
       SUM(CAST(f.post_created AS INT)) AS created
INTO #a13_posts
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
GROUP BY f.post_key
UNION ALL
SELECT 'python', f.post_key,
       SUM(CASE WHEN t.event_type_code = 'LI'  THEN 1 ELSE 0 END),
       SUM(CASE WHEN t.event_type_code = 'RET' THEN 1 ELSE 0 END),
       SUM(CASE WHEN t.event_type_code = 'REP' THEN 1 ELSE 0 END),
       SUM(CASE WHEN t.event_type_code = 'LI'  AND f.is_repeat = 0 THEN 1 ELSE 0 END),
       SUM(CASE WHEN t.event_type_code = 'RET' AND f.is_repeat = 0 THEN 1 ELSE 0 END),
       SUM(CASE WHEN t.event_type_code = 'REP' AND f.is_repeat = 0 THEN 1 ELSE 0 END),
       SUM(CAST(f.post_created AS INT))
FROM Group_ID_21.FACT_EVENTS_python f
JOIN Group_ID_21.DIM_EVENT_TYPE_python t ON t.event_type_key = f.event_type_key
GROUP BY f.post_key;

SELECT copy, SUM(CASE WHEN created > 0 THEN 1 ELSE 0 END) AS posts,
       SUM(CASE WHEN created = 0 THEN 1 ELSE 0 END) AS posts_with_events_but_no_counted_creation,
       SUM(likes) AS likes, SUM(retruths) AS retruths, SUM(replies) AS replies
FROM #a13_posts GROUP BY copy ORDER BY copy;

-- ===== C2. The file =====
DROP TABLE IF EXISTS #a13_values;
WITH p AS (
    SELECT a.*, d.has_copied_counters, d.scrape_year
    FROM #a13_posts a
    JOIN Group_ID_21.DIM_POST_IS d ON d.post_key = a.post_key          -- both copies share the post keys (W14)
    WHERE a.created > 0
),
r AS (
    SELECT copy, 1 AS reading_id, 'all' AS reading, post_key, likes AS l, retruths AS rt, replies AS rp FROM p
    UNION ALL SELECT copy, 2, 'without_copied', post_key, likes, retruths, replies FROM p WHERE has_copied_counters = 0
    UNION ALL SELECT copy, 3, 'without_repeats', post_key, likes_nr, retruths_nr, replies_nr FROM p
    UNION ALL SELECT copy, 4, 'scrape_2022', post_key, likes, retruths, replies FROM p WHERE scrape_year = 2022
    UNION ALL SELECT copy, 5, 'scrape_2024', post_key, likes, retruths, replies FROM p WHERE scrape_year = 2024
)
SELECT copy, reading_id, reading, post_key, 1 AS measure_id, 'likes' AS measure, CAST(l AS BIGINT) AS v INTO #a13_values FROM r
UNION ALL SELECT copy, reading_id, reading, post_key, 2, 'retruths', rt FROM r
UNION ALL SELECT copy, reading_id, reading, post_key, 3, 'replies', rp FROM r
UNION ALL SELECT copy, reading_id, reading, post_key, 4, 'engagement', l + rt + rp FROM r;

DROP TABLE IF EXISTS #a13_result;
WITH ranked AS (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY copy, reading_id, measure_id ORDER BY v DESC, post_key) AS rn,
              COUNT(*) OVER (PARTITION BY copy, reading_id, measure_id) AS posts,
              SUM(v) OVER (PARTITION BY copy, reading_id, measure_id) AS total,
              SUM(CASE WHEN v = 0 THEN 1 ELSE 0 END) OVER (PARTITION BY copy, reading_id, measure_id) AS posts_with_zero
    FROM #a13_values
),
pct AS (SELECT * FROM (VALUES (1), (5), (10), (25), (50), (100)) AS x(top_pct_of_posts))
SELECT r.copy, r.reading_id, r.reading, r.measure_id, r.measure, r.posts, r.total, r.posts_with_zero,
       CAST(ROUND(100.0 * r.posts_with_zero / r.posts, 4) AS DECIMAL(18,4)) AS zero_pct,
       x.top_pct_of_posts, (r.posts * x.top_pct_of_posts + 99) / 100 AS top_posts,
       SUM(r.v) AS top_sum,
       CAST(ROUND(100.0 * SUM(r.v) / NULLIF(r.total, 0), 4) AS DECIMAL(18,4)) AS top_share_pct
INTO #a13_result
FROM ranked r CROSS JOIN pct x
WHERE r.rn <= (r.posts * x.top_pct_of_posts + 99) / 100
GROUP BY r.copy, r.reading_id, r.reading, r.measure_id, r.measure, r.posts, r.total, r.posts_with_zero, x.top_pct_of_posts;

-- C2a. Summary per copy: compare with the column sums of concentration_<copy>.csv
SELECT copy, COUNT(*) AS rows_, SUM(top_sum) AS sum_top_sum, SUM(top_posts) AS sum_top_posts
FROM #a13_result GROUP BY copy ORDER BY copy;

-- C2b. Every row, in the order of the file
SELECT copy, reading, measure, posts, total, posts_with_zero, zero_pct, top_pct_of_posts, top_posts, top_sum, top_share_pct
FROM #a13_result ORDER BY copy, reading_id, measure_id, top_pct_of_posts;

-- ===== C3. For the report: the same shares on DIM_POST's counters (Leslie's first version) =====
-- The counters include the ARFF posts, whose counters are not compressed (median engagement 14,458 against 1),
-- and the posts without server events; the events are what Assignments 7-21 analyse (clarification sheet, D3, W3).
WITH c AS (
    SELECT post_key, post_source, CAST(like_count + retruth_count + reply_count AS BIGINT) AS e
    FROM Group_ID_21.DIM_POST_IS
    WHERE post_key <> -1 AND like_count IS NOT NULL AND retruth_count IS NOT NULL AND reply_count IS NOT NULL
),
r AS (SELECT *, ROW_NUMBER() OVER (ORDER BY e DESC, post_key) AS rn, COUNT(*) OVER () AS n, SUM(e) OVER () AS t FROM c)
SELECT 'counters, all sources' AS reading, MAX(n) AS posts,
       CAST(ROUND(100.0 * SUM(CASE WHEN rn <= (n * 1 + 99) / 100 THEN e END) / MAX(t), 2) AS DECIMAL(6,2)) AS top1_pct,
       CAST(ROUND(100.0 * SUM(CASE WHEN rn <= (n * 5 + 99) / 100 THEN e END) / MAX(t), 2) AS DECIMAL(6,2)) AS top5_pct,
       CAST(ROUND(100.0 * SUM(CASE WHEN post_source = 'arff' THEN e END) / MAX(t), 2) AS DECIMAL(6,2)) AS arff_share_of_engagement_pct,
       SUM(CASE WHEN post_source = 'arff' AND rn <= (n * 5 + 99) / 100 THEN 1 ELSE 0 END) AS arff_posts_in_top5
FROM r;

-- ===== C4. For the report: the 20 posts with the most engagement (full table) =====
SELECT TOP 20 v.post_key, d.post_id, d.post_kind, u.username AS author, c.category_name,
       d.has_copied_counters, d.dominant_post, d.scrape_year,
       a.likes, a.retruths, a.replies, a.likes + a.retruths + a.replies AS engagement
FROM #a13_values v
JOIN #a13_posts a ON a.copy = v.copy AND a.post_key = v.post_key
JOIN Group_ID_21.DIM_POST_IS d ON d.post_key = v.post_key
JOIN Group_ID_21.DIM_USER_IS u ON u.user_key = d.author_user_key
JOIN Group_ID_21.DIM_CATEGORY_IS c ON c.category_key = d.category_key
WHERE v.copy = 'IS' AND v.reading_id = 1 AND v.measure_id = 4
ORDER BY v.v DESC, v.post_key;
