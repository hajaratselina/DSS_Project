-- Assignment 11 · The trending and flopping results without repeated likes (D4b)
-- D4b: results that rank or compare users (Q8, Q11, Q15) are also shown without repeats. A repeated like is an LI event
-- that repeats a (post, user) already liked (is_repeat = 1; 52% of all likes, Assignment 10 C4). Here every post's likes
-- are counted twice: as given (the published result) and without repeats; each author's mean and sd, the trending and
-- flopping tests and the per-category shares are then computed for both. READ-ONLY. Full table (_IS) only.
-- Posts, authors and the Trump posts as in Assignment11_check.sql (L-15).
--
-- C1  totals: posts, trending, flopping, users with a trending post, for every post and for the reposts of Trump
-- C2  per category: share of trending and flopping posts, with and without repeats, and the rank of each category
USE Group_ID_21_DB;
GO

DROP TABLE IF EXISTS #nr_posts;
WITH ev AS (
    SELECT f.post_key, f.author_user_key, f.category_key,
           CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END                         AS li,
           CASE WHEN t.event_type_code = 'LI' AND f.is_repeat = 0 THEN 1 ELSE 0 END     AS li_norep,
           CAST(f.post_created AS INT)                                                  AS created
    FROM Group_ID_21.FACT_EVENTS_IS f
    JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    WHERE t.event_type_code = 'LI' OR f.post_created = 1
),
posts AS (
    SELECT post_key, author_user_key, category_key, SUM(li) AS likes, SUM(li_norep) AS likes_norep, SUM(created) AS created
    FROM ev GROUP BY post_key, author_user_key, category_key
)
SELECT p.post_key, p.author_user_key, p.category_key, p.likes, p.likes_norep,
       CASE WHEN d.reposts_trump = 1
              OR (qu.user_id = 27 AND q.post_kind <> 'retruth' AND au.user_id <> 27) THEN 1 ELSE 0 END AS trump_post
INTO #nr_posts
FROM posts p
JOIN Group_ID_21.DIM_POST_IS d       ON d.post_key = p.post_key
JOIN Group_ID_21.DIM_USER_IS au      ON au.user_key = d.author_user_key
LEFT JOIN Group_ID_21.DIM_POST_IS q  ON q.post_id = d.quoted_post_id
LEFT JOIN Group_ID_21.DIM_USER_IS qu ON qu.user_key = q.author_user_key
WHERE p.created > 0 AND p.author_user_key <> -1;
GO

DROP TABLE IF EXISTS #nr_flags;
WITH authors AS (
    SELECT author_user_key,
           AVG(CAST(likes AS FLOAT)) AS m,  STDEVP(CAST(likes AS FLOAT)) AS s,
           AVG(CAST(likes_norep AS FLOAT)) AS mn, STDEVP(CAST(likes_norep AS FLOAT)) AS sn
    FROM #nr_posts GROUP BY author_user_key
)
SELECT p.author_user_key, p.category_key, p.trump_post,
       CASE WHEN a.s > 0  AND p.likes >= a.m + a.s           THEN 1 ELSE 0 END AS trending,
       CASE WHEN a.s > 0  AND p.likes <= a.m - a.s           THEN 1 ELSE 0 END AS flopping,
       CASE WHEN a.sn > 0 AND p.likes_norep >= a.mn + a.sn   THEN 1 ELSE 0 END AS trending_nr,
       CASE WHEN a.sn > 0 AND p.likes_norep <= a.mn - a.sn   THEN 1 ELSE 0 END AS flopping_nr
INTO #nr_flags
FROM #nr_posts p JOIN authors a ON a.author_user_key = p.author_user_key;
GO

-- ===== C1. Totals =====
SELECT 'C1' AS chk, x.which, COUNT(*) AS posts,
       SUM(trending) AS trending, SUM(flopping) AS flopping,
       SUM(trending_nr) AS trending_without_repeats, SUM(flopping_nr) AS flopping_without_repeats,
       COUNT(DISTINCT CASE WHEN trending = 1 THEN author_user_key END)    AS users_trending,
       COUNT(DISTINCT CASE WHEN trending_nr = 1 THEN author_user_key END) AS users_trending_without_repeats
FROM (SELECT 'every post' AS which, * FROM #nr_flags
      UNION ALL SELECT 'reposts of Trump', * FROM #nr_flags WHERE trump_post = 1) x
GROUP BY x.which ORDER BY x.which DESC;
-- 'every post', with repeats: must equal trending_IS.csv (890,277 posts, 57,990 trending, 9,257 flopping);
-- 'reposts of Trump': trending_trump_IS.csv (33,498 posts, 45 trending, 260 flopping).
GO

-- ===== C2. Per category: shares with and without repeats =====
WITH r AS (
    SELECT category_key,
           100.0 * SUM(trending) / COUNT(*) AS t, 100.0 * SUM(trending_nr) / COUNT(*) AS tn,
           100.0 * SUM(flopping) / COUNT(*) AS f, 100.0 * SUM(flopping_nr) / COUNT(*) AS fn
    FROM #nr_flags GROUP BY category_key
)
SELECT 'C2' AS chk, c.category_code,
       CAST(r.t AS DECIMAL(5, 1)) AS trending_pct, CAST(r.tn AS DECIMAL(5, 1)) AS trending_pct_without_repeats,
       CAST(r.f AS DECIMAL(5, 1)) AS flopping_pct, CAST(r.fn AS DECIMAL(5, 1)) AS flopping_pct_without_repeats,
       RANK() OVER (ORDER BY r.t DESC) AS rank_with, RANK() OVER (ORDER BY r.tn DESC) AS rank_without
FROM r JOIN Group_ID_21.DIM_CATEGORY_IS c ON c.category_key = r.category_key
ORDER BY rank_with;
-- With repeats: must equal the per-category shares of the README (No text 15.5%, Campaign 10.8% ... Reactions 3.8%).
GO

DROP TABLE IF EXISTS #nr_flags;
DROP TABLE IF EXISTS #nr_posts;
GO
