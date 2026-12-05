-- Assignment 12 · Independent check of the SSIS packages BigAccounts_IS.dtsx and BigAccounts_python.dtsx
-- Recomputes the two result files of each copy with plain SQL (window functions, which SSIS lacks) and compares them
-- with what the packages wrote:
--   results\big_accounts_<copy>.csv   every account with at least 1,000,000 followers: reach and audience concentration
--   results\top_likers_<copy>.csv     each account's top 10 likers (rank = 1 + likers with more likes; ties share a rank)
-- READ-ONLY: only SELECTs and temporary tables. Schema v6. Run the whole script in one window (C1 builds #a12_likes).
--
-- How Q12 is read (DECISIONS.md Q12, DECISION_LOG L-17):
--   big account = DIM_USER.follower_count >= 1,000,000 (the 2022 profile snapshot); every one is listed, also without posts
--   posts = post_created = 1 on the account's posts; likes = LI events on them, every date, repeats counted (D3, D4b)
--   *_nc = without the retruths with copied counters (D4a, L-13)
--   likes_known = likes by a known user (actor <> -1); distinct_likers = known users who liked; likes_per_liker
--   top10_likes = likes of the 10 known users who liked the account most (ties do not change the sum)
--   repeat_likes = LI events with is_repeat = 1 (only known users repeat)
--   without repeats (D4b): likes_known_norep = known likes with is_repeat = 0 = distinct (post, liker) pairs;
--   top10_posts_liked = the same top 10 measured by distinct posts liked
--   shares in %, ratios rounded to 4 decimals; empty when the denominator is 0
--
-- C1  the big accounts and the likes on their posts (kept in #a12_likes)
-- C2  file 1 recomputed: a) summary per copy  b) every row, to compare with big_accounts_<copy>.csv
-- C3  file 2 recomputed with RANK(): every row, to compare with top_likers_<copy>.csv
-- C4  for the report: do the same users top every big account? (top-10 likers shared between accounts)
-- C5  for the report: the same measures for every account with 100,000+ followers, by follower band (context)
USE Group_ID_21_DB;
GO

-- ===== C1. The big accounts and every like or creation on their posts =====
DROP TABLE IF EXISTS #a12_big;
SELECT 'IS' AS copy, user_key, username, follower_count, following_count
INTO #a12_big
FROM Group_ID_21.DIM_USER_IS WHERE follower_count >= 1000000
UNION ALL
SELECT 'python', user_key, username, follower_count, following_count
FROM Group_ID_21.DIM_USER_python WHERE follower_count >= 1000000;

DROP TABLE IF EXISTS #a12_likes;
SELECT 'IS' AS copy, f.author_user_key, f.actor_user_key, f.post_key,
       CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END AS is_like,
       CAST(f.post_created AS INT) AS created, CAST(f.is_repeat AS INT) AS is_repeat,
       CAST(p.has_copied_counters AS INT) AS copied
INTO #a12_likes
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
JOIN Group_ID_21.DIM_POST_IS p       ON p.post_key = f.post_key
WHERE f.author_user_key IN (SELECT user_key FROM #a12_big WHERE copy = 'IS')
  AND (t.event_type_code = 'LI' OR f.post_created = 1)
UNION ALL
SELECT 'python', f.author_user_key, f.actor_user_key, f.post_key,
       CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END, CAST(f.post_created AS INT), CAST(f.is_repeat AS INT),
       CAST(p.has_copied_counters AS INT)
FROM Group_ID_21.FACT_EVENTS_python f
JOIN Group_ID_21.DIM_EVENT_TYPE_python t ON t.event_type_key = f.event_type_key
JOIN Group_ID_21.DIM_POST_python p       ON p.post_key = f.post_key
WHERE f.author_user_key IN (SELECT user_key FROM #a12_big WHERE copy = 'python')
  AND (t.event_type_code = 'LI' OR f.post_created = 1);

SELECT copy, COUNT(DISTINCT author_user_key) AS accounts_with_events, SUM(created) AS posts, SUM(is_like) AS likes,
       (SELECT COUNT(*) FROM #a12_big b WHERE b.copy = l.copy) AS big_accounts
FROM #a12_likes l GROUP BY copy ORDER BY copy;

-- ===== C2. File 1: one row per big account =====
DROP TABLE IF EXISTS #a12_accounts;
WITH acc AS (
    SELECT copy, author_user_key,
           SUM(created) AS posts, SUM(is_like) AS likes,
           SUM(created * (1 - copied)) AS posts_nc, SUM(is_like * (1 - copied)) AS likes_nc,
           SUM(CASE WHEN is_like = 1 AND actor_user_key <> -1 THEN 1 ELSE 0 END) AS likes_known,
           SUM(is_like * is_repeat) AS repeat_likes,
           SUM(CASE WHEN is_like = 1 AND actor_user_key <> -1 AND is_repeat = 0 THEN 1 ELSE 0 END) AS likes_known_norep
    FROM #a12_likes GROUP BY copy, author_user_key
),
liker AS (
    SELECT copy, author_user_key, actor_user_key, COUNT(*) AS likes, SUM(1 - is_repeat) AS posts_liked
    FROM #a12_likes WHERE is_like = 1 AND actor_user_key <> -1
    GROUP BY copy, author_user_key, actor_user_key
),
ranked AS (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY copy, author_user_key ORDER BY likes DESC, actor_user_key) AS rn_likes,
              ROW_NUMBER() OVER (PARTITION BY copy, author_user_key ORDER BY posts_liked DESC, actor_user_key) AS rn_posts
    FROM liker
),
lk AS (
    SELECT copy, author_user_key, COUNT(*) AS distinct_likers,
           SUM(CASE WHEN rn_likes <= 10 THEN likes ELSE 0 END) AS top10_likes,
           SUM(CASE WHEN rn_posts <= 10 THEN posts_liked ELSE 0 END) AS top10_posts_liked
    FROM ranked GROUP BY copy, author_user_key
)
SELECT b.copy, b.user_key AS author_user_key, b.username, b.follower_count, b.following_count,
       ISNULL(a.posts, 0) AS posts, ISNULL(a.likes, 0) AS likes,
       CAST(ROUND(1.0 * a.likes / NULLIF(a.posts, 0), 4) AS DECIMAL(18,4)) AS likes_per_post,
       CAST(ROUND(1000.0 * a.likes / NULLIF(a.posts, 0) / b.follower_count, 4) AS DECIMAL(18,4)) AS likes_per_post_per_1k_followers,
       ISNULL(a.posts_nc, 0) AS posts_nc, ISNULL(a.likes_nc, 0) AS likes_nc,
       CAST(ROUND(1.0 * a.likes_nc / NULLIF(a.posts_nc, 0), 4) AS DECIMAL(18,4)) AS likes_per_post_nc,
       ISNULL(a.likes_known, 0) AS likes_known, ISNULL(l.distinct_likers, 0) AS distinct_likers,
       CAST(ROUND(1.0 * a.likes_known / NULLIF(l.distinct_likers, 0), 4) AS DECIMAL(18,4)) AS likes_per_liker,
       ISNULL(l.top10_likes, 0) AS top10_likes,
       CAST(ROUND(100.0 * l.top10_likes / NULLIF(a.likes_known, 0), 4) AS DECIMAL(18,4)) AS top10_pct,
       ISNULL(a.repeat_likes, 0) AS repeat_likes,
       CAST(ROUND(100.0 * a.repeat_likes / NULLIF(a.likes_known, 0), 4) AS DECIMAL(18,4)) AS repeat_pct,
       ISNULL(a.likes_known_norep, 0) AS likes_known_norep, ISNULL(l.top10_posts_liked, 0) AS top10_posts_liked,
       CAST(ROUND(100.0 * l.top10_posts_liked / NULLIF(a.likes_known_norep, 0), 4) AS DECIMAL(18,4)) AS top10_norep_pct
INTO #a12_accounts
FROM #a12_big b
LEFT JOIN acc a ON a.copy = b.copy AND a.author_user_key = b.user_key
LEFT JOIN lk l  ON l.copy = b.copy AND l.author_user_key = b.user_key;

-- C2a. Summary per copy: compare with the column sums of big_accounts_<copy>.csv
SELECT copy, COUNT(*) AS rows_, SUM(posts) AS posts, SUM(likes) AS likes, SUM(likes_known) AS likes_known,
       SUM(distinct_likers) AS distinct_likers, SUM(top10_likes) AS top10_likes, SUM(repeat_likes) AS repeat_likes,
       SUM(top10_posts_liked) AS top10_posts_liked
FROM #a12_accounts GROUP BY copy ORDER BY copy;

-- C2b. Every row, in the order of the file
SELECT * FROM #a12_accounts ORDER BY copy, follower_count DESC, author_user_key;

-- ===== C3. File 2: the top 10 likers of each account (RANK: ties share a rank) =====
WITH liker AS (
    SELECT copy, author_user_key, actor_user_key, COUNT(*) AS likes, SUM(1 - is_repeat) AS posts_liked
    FROM #a12_likes WHERE is_like = 1 AND actor_user_key <> -1
    GROUP BY copy, author_user_key, actor_user_key
),
r AS (SELECT *, RANK() OVER (PARTITION BY copy, author_user_key ORDER BY likes DESC) AS rank_ FROM liker)
SELECT r.copy, r.author_user_key, b.username, r.rank_ AS [rank], r.actor_user_key AS liker_user_key,
       u.username AS liker_username, u.follower_count AS liker_follower_count, r.likes, r.posts_liked,
       CAST(ROUND(100.0 * r.likes / a.likes_known, 4) AS DECIMAL(18,4)) AS likes_pct_of_account
FROM r
JOIN #a12_big b ON b.copy = r.copy AND b.user_key = r.author_user_key
JOIN Group_ID_21.DIM_USER_IS u ON u.user_key = r.actor_user_key          -- both copies share the user keys (W14)
JOIN #a12_accounts a ON a.copy = r.copy AND a.author_user_key = r.author_user_key
WHERE r.rank_ <= 10
ORDER BY r.copy, b.follower_count DESC, r.author_user_key, r.rank_, r.actor_user_key;

-- ===== C4. For the report: the same super-likers on every big account? (full table only) =====
WITH liker AS (
    SELECT author_user_key, actor_user_key, COUNT(*) AS likes
    FROM #a12_likes WHERE copy = 'IS' AND is_like = 1 AND actor_user_key <> -1
    GROUP BY author_user_key, actor_user_key
),
r AS (SELECT *, RANK() OVER (PARTITION BY author_user_key ORDER BY likes DESC) AS rank_ FROM liker),
top_ AS (SELECT actor_user_key, COUNT(*) AS accounts_topped, SUM(likes) AS likes_on_topped FROM r WHERE rank_ <= 10 GROUP BY actor_user_key)
SELECT t.actor_user_key AS liker_user_key, u.username, u.follower_count, t.accounts_topped, t.likes_on_topped,
       (SELECT COUNT(DISTINCT author_user_key) FROM liker l WHERE l.actor_user_key = t.actor_user_key) AS big_accounts_liked,
       (SELECT SUM(likes) FROM liker l WHERE l.actor_user_key = t.actor_user_key) AS likes_on_big_accounts,
       CAST(ROUND(100.0 * (SELECT SUM(likes) FROM liker l WHERE l.actor_user_key = t.actor_user_key)
                  / (SELECT SUM(likes) FROM liker), 4) AS DECIMAL(18,4)) AS pct_of_known_likes_on_big_accounts
FROM top_ t JOIN Group_ID_21.DIM_USER_IS u ON u.user_key = t.actor_user_key
ORDER BY t.accounts_topped DESC, t.likes_on_topped DESC;

-- ===== C5. For the report: the same measures for every account with 100,000+ followers, by band (full table only) =====
WITH acc AS (
    SELECT u.user_key, u.follower_count,
           CASE WHEN u.follower_count >= 1000000 THEN '1 M+' WHEN u.follower_count >= 500000 THEN '500 k - 1 M'
                WHEN u.follower_count >= 250000 THEN '250 k - 500 k' ELSE '100 k - 250 k' END AS band
    FROM Group_ID_21.DIM_USER_IS u WHERE u.follower_count >= 100000
),
ev AS (
    SELECT a.band, a.user_key, a.follower_count, f.actor_user_key, f.post_key,
           CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END AS is_like, CAST(f.post_created AS INT) AS created,
           CAST(f.is_repeat AS INT) AS is_repeat
    FROM Group_ID_21.FACT_EVENTS_IS f
    JOIN acc a ON a.user_key = f.author_user_key
    JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    WHERE t.event_type_code = 'LI' OR f.post_created = 1
),
per_acc AS (
    SELECT band, user_key, follower_count, SUM(created) AS posts, SUM(is_like) AS likes,
           SUM(CASE WHEN is_like = 1 AND actor_user_key <> -1 THEN 1 ELSE 0 END) AS likes_known,
           SUM(is_like * is_repeat) AS repeat_likes
    FROM ev GROUP BY band, user_key, follower_count
),
liker AS (
    SELECT user_key, actor_user_key, COUNT(*) AS likes,
           ROW_NUMBER() OVER (PARTITION BY user_key ORDER BY COUNT(*) DESC, actor_user_key) AS rn
    FROM ev WHERE is_like = 1 AND actor_user_key <> -1 GROUP BY user_key, actor_user_key
),
lk AS (SELECT user_key, COUNT(*) AS likers, SUM(CASE WHEN rn <= 10 THEN likes ELSE 0 END) AS top10 FROM liker GROUP BY user_key)
SELECT p.band, COUNT(*) AS accounts_with_posts, SUM(p.posts) AS posts, SUM(p.likes) AS likes,
       CAST(ROUND(1.0 * SUM(p.likes) / NULLIF(SUM(p.posts), 0), 4) AS DECIMAL(18,4)) AS likes_per_post,
       CAST(ROUND(100.0 * SUM(l.top10) / NULLIF(SUM(p.likes_known), 0), 4) AS DECIMAL(18,4)) AS top10_pct_pooled,
       CAST(ROUND(100.0 * SUM(p.repeat_likes) / NULLIF(SUM(p.likes_known), 0), 4) AS DECIMAL(18,4)) AS repeat_pct_pooled,
       CAST(ROUND(1.0 * SUM(p.likes_known) / NULLIF(SUM(l.likers), 0), 4) AS DECIMAL(18,4)) AS likes_per_liker
FROM per_acc p LEFT JOIN lk l ON l.user_key = p.user_key
WHERE p.posts > 0
GROUP BY p.band ORDER BY MIN(p.follower_count) DESC;
