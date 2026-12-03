-- Assignment 9 · Independent check of the SSIS packages CumulativeLikes_IS.dtsx and CumulativeLikes_python.dtsx
-- Recomputes the result with plain SQL and compares it with what the packages wrote
-- (results\cumulative_likes_IS.csv, results\cumulative_likes_python.csv).
-- READ-ONLY: only SELECTs. Schema v6: dates are US Eastern days (L-07); placeholder dates are the unknown date -1 (L-01).
--
-- How Q9 is read (DECISIONS.md Q9, DECISION_LOG L-12):
--   likes = LI events on the category's posts; posts = the category's posts created (post_created = 1, retruths included, L2)
--   month = the month of the event (the like, or the post's creation); events with an unknown date are left out
--   ratio(c, m) = likes of c from the first month up to m / posts of c from the first month up to m
--
-- C1  coverage: likes and posts in each copy, and how many are left out (unknown date)
-- C2  the whole result recomputed with window functions (SUM ... OVER), the analytic-SQL running total
--     -> row count, totals and every row must equal the package's CSV
-- C3  spot check without DIM_DATE and without window functions: 3 categories x 3 months, counted on date_key only
-- C4  for the report: the ratio at the last month per category, the dominant posts' share of the likes
-- C5  for the report: the other readings of "total number of posts" (not the result, see L-12)
-- C6  for the report: the likes on retruths with copied counters (D4a), and the ratio without those posts
USE Group_ID_21_DB;
GO

-- ===== C1. Coverage per copy =====
SELECT 'C1' AS chk, x.copy,
       SUM(CASE WHEN x.code = 'LI' THEN 1 ELSE 0 END)                         AS likes_all,
       SUM(CASE WHEN x.code = 'LI' AND x.date_usable = 0 THEN 1 ELSE 0 END)   AS likes_unknown_date,     -- left out
       SUM(CAST(x.post_created AS INT))                                        AS posts_all,              -- _IS: 890,277 (Assignment 7)
       SUM(CASE WHEN x.post_created = 1 AND x.date_usable = 0 THEN 1 ELSE 0 END) AS posts_unknown_date    -- expected 0: creations take the post's time
FROM (
    SELECT 'IS' AS copy, t.event_type_code AS code, f.date_usable, f.post_created
    FROM Group_ID_21.FACT_EVENTS_IS f
    JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    UNION ALL
    SELECT 'python', t.event_type_code, f.date_usable, f.post_created
    FROM Group_ID_21.FACT_EVENTS_python f
    JOIN Group_ID_21.DIM_EVENT_TYPE_python t ON t.event_type_key = f.event_type_key
) x
GROUP BY x.copy
ORDER BY x.copy;
-- In C2, the cumulative figures of each category's last month must add up to likes_all - likes_unknown_date
-- and to posts_all - posts_unknown_date.
GO

-- ===== C2. The result, recomputed with window functions =====
-- Months: every month in which some category has a like or a post. A category's rows start at its first month
-- with a like or a post; later months without activity repeat the cumulative figures (likes_month = posts_month = 0).
-- This is what the package does with Merge Join (every month paired with every earlier monthly row) + Aggregate.
-- The result is kept in #a9 for C4 and C5: run the whole script in one SSMS window.
DROP TABLE IF EXISTS #a9;
WITH ev AS (
    SELECT 'IS' AS copy, f.category_key, d.month_key,
           CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END AS likes,
           CAST(f.post_created AS INT) AS posts
    FROM Group_ID_21.FACT_EVENTS_IS f
    JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    JOIN Group_ID_21.DIM_DATE_IS d       ON d.date_key = f.date_key
    WHERE f.date_usable = 1 AND (t.event_type_code = 'LI' OR f.post_created = 1)
    UNION ALL
    SELECT 'python', f.category_key, d.month_key,
           CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END,
           CAST(f.post_created AS INT)
    FROM Group_ID_21.FACT_EVENTS_python f
    JOIN Group_ID_21.DIM_EVENT_TYPE_python t ON t.event_type_key = f.event_type_key
    JOIN Group_ID_21.DIM_DATE_python d       ON d.date_key = f.date_key
    WHERE f.date_usable = 1 AND (t.event_type_code = 'LI' OR f.post_created = 1)
),
per_month AS (
    SELECT copy, category_key, month_key, CAST(SUM(likes) AS BIGINT) AS likes_month, CAST(SUM(posts) AS BIGINT) AS posts_month
    FROM ev GROUP BY copy, category_key, month_key
),
months AS (SELECT DISTINCT copy, month_key FROM per_month),
first_month AS (SELECT copy, category_key, MIN(month_key) AS first_month FROM per_month GROUP BY copy, category_key),
grid AS (
    SELECT fm.copy, fm.category_key, mo.month_key,
           COALESCE(pm.likes_month, 0) AS likes_month, COALESCE(pm.posts_month, 0) AS posts_month
    FROM first_month fm
    JOIN months mo ON mo.copy = fm.copy AND mo.month_key >= fm.first_month
    LEFT JOIN per_month pm ON pm.copy = fm.copy AND pm.category_key = fm.category_key AND pm.month_key = mo.month_key
),
cum AS (
    SELECT g.*,
           SUM(likes_month) OVER (PARTITION BY copy, category_key ORDER BY month_key ROWS UNBOUNDED PRECEDING) AS cum_likes,
           SUM(posts_month) OVER (PARTITION BY copy, category_key ORDER BY month_key ROWS UNBOUNDED PRECEDING) AS cum_posts,
           MAX(month_key)   OVER (PARTITION BY copy, category_key) AS last_month
    FROM grid g
)
SELECT * INTO #a9 FROM cum;

-- C2a. Summary per copy: rows = the CSV's data rows; the last-month totals must match C1
SELECT 'C2a' AS chk, copy, COUNT(*) AS result_rows, COUNT(DISTINCT category_key) AS categories,
       MIN(month_key) AS first_month, MAX(month_key) AS last_month, COUNT(DISTINCT month_key) AS months,
       SUM(CASE WHEN month_key = last_month THEN cum_likes ELSE 0 END) AS total_likes_known_date,
       SUM(CASE WHEN month_key = last_month THEN cum_posts ELSE 0 END) AS total_posts_known_date,
       SUM(CASE WHEN cum_posts = 0 THEN 1 ELSE 0 END)                  AS rows_without_ratio,   -- likes before the first post
       SUM(CASE WHEN likes_month = 0 AND posts_month = 0 THEN 1 ELSE 0 END) AS months_without_activity
FROM #a9 GROUP BY copy ORDER BY copy;

-- C2b. Every row, in the CSV's order (compare with results\cumulative_likes_IS.csv / _python.csv)
SELECT a.copy, a.category_key, c.category_code, c.category_name, a.month_key,
       a.likes_month, a.posts_month, a.cum_likes, a.cum_posts,
       CASE WHEN a.cum_posts = 0 THEN NULL
            ELSE CAST(ROUND(CAST(a.cum_likes AS DECIMAL(38, 10)) / a.cum_posts, 4) AS DECIMAL(18, 4)) END AS ratio
FROM #a9 a
JOIN Group_ID_21.DIM_CATEGORY_IS c ON c.category_key = a.category_key
ORDER BY a.copy, a.category_key, a.month_key;
GO

-- ===== C3. Spot check on the full table, without DIM_DATE and without window functions =====
-- date_key is YYYYMMDD (US Eastern), so "up to the end of month m" is date_key <= m * 100 + 31; -1 is excluded by date_usable.
-- Compare each value with the rows (category, 202207 / 202312 / 202407) of cumulative_likes_IS.csv.
SELECT 'C3' AS chk, c.category_code,
       SUM(CASE WHEN t.event_type_code = 'LI' AND f.date_key <= 20220731 THEN 1 ELSE 0 END) AS cum_likes_202207,
       SUM(CASE WHEN f.post_created = 1       AND f.date_key <= 20220731 THEN 1 ELSE 0 END) AS cum_posts_202207,
       SUM(CASE WHEN t.event_type_code = 'LI' AND f.date_key <= 20231231 THEN 1 ELSE 0 END) AS cum_likes_202312,
       SUM(CASE WHEN f.post_created = 1       AND f.date_key <= 20231231 THEN 1 ELSE 0 END) AS cum_posts_202312,
       SUM(CASE WHEN t.event_type_code = 'LI' AND f.date_key <= 20240731 THEN 1 ELSE 0 END) AS cum_likes_202407,
       SUM(CASE WHEN f.post_created = 1       AND f.date_key <= 20240731 THEN 1 ELSE 0 END) AS cum_posts_202407,
       SUM(CASE WHEN t.event_type_code = 'LI' AND f.date_key BETWEEN 20240701 AND 20240731 THEN 1 ELSE 0 END) AS likes_month_202407,
       SUM(CASE WHEN f.post_created = 1       AND f.date_key BETWEEN 20240701 AND 20240731 THEN 1 ELSE 0 END) AS posts_month_202407
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
JOIN Group_ID_21.DIM_CATEGORY_IS c   ON c.category_key = f.category_key
WHERE f.date_usable = 1 AND c.category_code IN ('elec', 'covid', 'react')
GROUP BY c.category_code
ORDER BY c.category_code;
GO

-- ===== C4. For the report =====
-- C4a. The ratio at each category's last month (likes so far per post so far), full table, highest first
SELECT 'C4a' AS chk, c.category_code, c.category_name, a.month_key AS last_month, a.cum_likes, a.cum_posts,
       CAST(ROUND(CAST(a.cum_likes AS DECIMAL(38, 10)) / NULLIF(a.cum_posts, 0), 4) AS DECIMAL(18, 4)) AS ratio
FROM #a9 a
JOIN Group_ID_21.DIM_CATEGORY_IS c ON c.category_key = a.category_key
WHERE a.copy = 'IS' AND a.month_key = a.last_month
ORDER BY ratio DESC;

-- C4b. Likes on the dominant posts (D4a), per category: the main result keeps them; they are part of the copied counters of C6 (L-13)
SELECT 'C4b' AS chk, c.category_code,
       SUM(CASE WHEN f.dominant_post = 1 THEN 1 ELSE 0 END) AS likes_on_dominant_posts,
       COUNT(*) AS likes_known_date,
       CAST(100.0 * SUM(CASE WHEN f.dominant_post = 1 THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5, 2)) AS pct
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
JOIN Group_ID_21.DIM_CATEGORY_IS c   ON c.category_key = f.category_key
WHERE t.event_type_code = 'LI' AND f.date_usable = 1
GROUP BY c.category_code
HAVING SUM(CASE WHEN f.dominant_post = 1 THEN 1 ELSE 0 END) > 0;
GO

-- ===== C5. Other readings of "the total number of posts" (for the report; the CSV keeps the Q9 reading) =====
-- At each category's last month: (a) Q9, posts of the category so far; (b) all posts of the category (the same
-- denominator for every month); (c) the posts of every category so far; (d) the category's posts plus their reposts
-- counted as RET events. (b) equals (a) at the last month, so the readings differ only before it.
WITH last_row AS (
    SELECT a.category_key, a.month_key, a.cum_likes, a.cum_posts
    FROM #a9 a WHERE a.copy = 'IS' AND a.month_key = a.last_month
),
ret AS (
    SELECT f.category_key, COUNT(*) AS retruth_events
    FROM Group_ID_21.FACT_EVENTS_IS f
    JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    WHERE t.event_type_code = 'RET' AND f.date_usable = 1
    GROUP BY f.category_key
)
SELECT 'C5' AS chk, c.category_code, l.cum_likes, l.cum_posts,
       CAST(1.0 * l.cum_likes / NULLIF(l.cum_posts, 0) AS DECIMAL(18, 4))                                   AS a_q9,
       CAST(1.0 * l.cum_likes / NULLIF(SUM(l.cum_posts) OVER (), 0) AS DECIMAL(18, 4))                      AS c_all_categories,
       CAST(1.0 * l.cum_likes / NULLIF(l.cum_posts + COALESCE(r.retruth_events, 0), 0) AS DECIMAL(18, 4))   AS d_with_ret_events
FROM last_row l
JOIN Group_ID_21.DIM_CATEGORY_IS c ON c.category_key = l.category_key
LEFT JOIN ret r ON r.category_key = l.category_key
ORDER BY c.category_code;

DROP TABLE #a9;
GO

-- ===== C6. Retruths with copied counters (D4a), October 2024 =====
-- A retruth is not liked itself: a counter above zero on it is its original's, copied over, and the server generated
-- like events from it (has_copied_counters on the post; 5,756 truths posts, the nine dominant posts among them).
-- The main result keeps them, as every result does (D4a); this shows how much of each category's ratio they make.
SELECT 'C6' AS chk, c.category_code,
       SUM(CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END)                                AS likes,
       SUM(CASE WHEN t.event_type_code = 'LI' AND p.has_copied_counters = 1 THEN 1 ELSE 0 END)  AS likes_on_copied,
       CAST(100.0 * SUM(CASE WHEN t.event_type_code = 'LI' AND p.has_copied_counters = 1 THEN 1 ELSE 0 END)
            / NULLIF(SUM(CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END), 0) AS DECIMAL(5, 1)) AS pct_likes_on_copied,
       SUM(CAST(f.post_created AS INT))                                                          AS posts,
       SUM(CASE WHEN f.post_created = 1 AND p.has_copied_counters = 1 THEN 1 ELSE 0 END)         AS copied_posts,
       CAST(1.0 * SUM(CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END)
            / NULLIF(SUM(CAST(f.post_created AS INT)), 0) AS DECIMAL(18, 4))                      AS ratio,
       CAST(1.0 * SUM(CASE WHEN t.event_type_code = 'LI' AND p.has_copied_counters = 0 THEN 1 ELSE 0 END)
            / NULLIF(SUM(CASE WHEN f.post_created = 1 AND p.has_copied_counters = 0 THEN 1 ELSE 0 END), 0) AS DECIMAL(18, 4)) AS ratio_without_copied
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
JOIN Group_ID_21.DIM_POST_IS p       ON p.post_key = f.post_key
JOIN Group_ID_21.DIM_CATEGORY_IS c   ON c.category_key = f.category_key
WHERE f.date_usable = 1 AND (t.event_type_code = 'LI' OR f.post_created = 1)
GROUP BY c.category_code
ORDER BY ratio DESC;
GO
