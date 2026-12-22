-- Assignment 21: SQL check of the dashboard on Donald Trump's activity
-- Read-only
-- Trump = the user with user_id 27 (realDonaldTrump), as author of posts (his activity) and as actor (what he likes,
-- retruths or replies to). Posts = post_created = 1 (retruths included, L2). Engagement = likes + retruths + replies
-- (LI, RET, REP) on his posts, repeats counted (D3, D4b). Dates and hours US Eastern (D2). Only the server's events
-- (2022-2024): his ARFF posts of 2025-2026 have no events (D6)
-- C1 = the monthly chart, C2 = the hourly chart, C3 = the category chart, C4 = the cards
-- C5-C8 are for the README and the report, C9 for the cards, C10 for the tables with and without repeats (D4b)

-- C1. Per month: Trump's posts, the engagement on his posts, and his share of all posts and of all engagement.
WITH m AS (
  SELECT d.month_key,
         SUM(CASE WHEN u.user_id = 27 THEN CAST(f.post_created AS INT) ELSE 0 END) AS trump_posts,
         SUM(CASE WHEN u.user_id = 27 AND t.event_type_code IN ('LI','RET','REP') THEN 1 ELSE 0 END) AS trump_engagement,
         SUM(CAST(f.post_created AS INT)) AS all_posts,
         SUM(CASE WHEN t.event_type_code IN ('LI','RET','REP') THEN 1 ELSE 0 END) AS all_engagement
  FROM Group_ID_21.FACT_EVENTS_IS f
  JOIN Group_ID_21.DIM_DATE_IS       d ON d.date_key       = f.date_key
  JOIN Group_ID_21.DIM_USER_IS       u ON u.user_key       = f.author_user_key
  JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
  WHERE f.date_key <> -1
  GROUP BY d.month_key
)
SELECT month_key, trump_posts, trump_engagement,
       CAST(1.0 * trump_engagement / NULLIF(trump_posts, 0) AS DECIMAL(12,2)) AS trump_engagement_per_post,
       CAST(1.0 * all_engagement / NULLIF(all_posts, 0) AS DECIMAL(12,2)) AS all_engagement_per_post,
       CAST(100.0 * trump_posts / NULLIF(all_posts, 0) AS DECIMAL(6,2)) AS trump_share_of_posts_pct,
       CAST(100.0 * trump_engagement / NULLIF(all_engagement, 0) AS DECIMAL(6,2)) AS trump_share_of_engagement_pct
FROM m
ORDER BY month_key;

-- C2. When Trump posts: his posts by hour (US Eastern) in 2022 and 2024, as counts and as a share of the year,
--     beside the share of all users' posts in that hour. Creation times come from the post id, so they are exact (D1).
WITH h AS (
  SELECT d.[year], tm.[hour],
         SUM(CASE WHEN u.user_id = 27 THEN 1 ELSE 0 END) AS trump_posts,
         COUNT(*) AS all_posts
  FROM Group_ID_21.FACT_EVENTS_IS f
  JOIN Group_ID_21.DIM_DATE_IS d  ON d.date_key  = f.date_key
  JOIN Group_ID_21.DIM_TIME_IS tm ON tm.time_key = f.time_key
  JOIN Group_ID_21.DIM_USER_IS u  ON u.user_key  = f.author_user_key
  WHERE f.post_created = 1 AND d.[year] IN (2022, 2024)
  GROUP BY d.[year], tm.[hour]
)
SELECT [year], [hour], trump_posts,
       CAST(100.0 * trump_posts / NULLIF(SUM(trump_posts) OVER (PARTITION BY [year]), 0) AS DECIMAL(6,2)) AS trump_share_pct,
       CAST(100.0 * all_posts / SUM(all_posts) OVER (PARTITION BY [year]) AS DECIMAL(6,2)) AS all_share_pct
FROM h
ORDER BY [year], [hour];

-- C3. What Trump posts about: his posts by category per year, as a share of his posts that year, beside the share
--     of all users' posts in that category.
WITH c AS (
  SELECT d.[year], cat.category_name,
         SUM(CASE WHEN u.user_id = 27 THEN 1 ELSE 0 END) AS trump_posts,
         COUNT(*) AS all_posts
  FROM Group_ID_21.FACT_EVENTS_IS f
  JOIN Group_ID_21.DIM_DATE_IS     d   ON d.date_key       = f.date_key
  JOIN Group_ID_21.DIM_CATEGORY_IS cat ON cat.category_key = f.category_key
  JOIN Group_ID_21.DIM_USER_IS     u   ON u.user_key       = f.author_user_key
  WHERE f.post_created = 1 AND f.date_key <> -1
  GROUP BY d.[year], cat.category_name
)
SELECT [year], category_name, trump_posts,
       CAST(100.0 * trump_posts / NULLIF(SUM(trump_posts) OVER (PARTITION BY [year]), 0) AS DECIMAL(6,2)) AS trump_share_pct,
       CAST(100.0 * all_posts / SUM(all_posts) OVER (PARTITION BY [year]) AS DECIMAL(6,2)) AS all_share_pct
FROM c
ORDER BY [year], trump_posts DESC;

-- C4. The cards, per year: Trump's posts, the engagement on them, engagement per post (his and all users'),
--     and what he did himself as a user (likes, retruths, replies he made).
SELECT d.[year],
       SUM(CASE WHEN ua.user_id = 27 THEN CAST(f.post_created AS INT) ELSE 0 END) AS trump_posts,
       SUM(CASE WHEN ua.user_id = 27 AND t.event_type_code IN ('LI','RET','REP') THEN 1 ELSE 0 END) AS trump_engagement,
       CAST(1.0 * SUM(CASE WHEN ua.user_id = 27 AND t.event_type_code IN ('LI','RET','REP') THEN 1 ELSE 0 END)
            / NULLIF(SUM(CASE WHEN ua.user_id = 27 THEN CAST(f.post_created AS INT) ELSE 0 END), 0) AS DECIMAL(12,2))
            AS trump_engagement_per_post,
       CAST(1.0 * SUM(CASE WHEN t.event_type_code IN ('LI','RET','REP') THEN 1 ELSE 0 END)
            / NULLIF(SUM(CAST(f.post_created AS INT)), 0) AS DECIMAL(12,2)) AS all_engagement_per_post,
       SUM(CASE WHEN uc.user_id = 27 AND t.event_type_code IN ('LI','RET','REP') THEN 1 ELSE 0 END) AS trump_own_reactions
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_DATE_IS       d  ON d.date_key       = f.date_key
JOIN Group_ID_21.DIM_USER_IS       ua ON ua.user_key      = f.author_user_key
JOIN Group_ID_21.DIM_USER_IS       uc ON uc.user_key      = f.actor_user_key
JOIN Group_ID_21.DIM_EVENT_TYPE_IS t  ON t.event_type_key = f.event_type_key
WHERE f.date_key <> -1
GROUP BY d.[year]
ORDER BY d.[year];

-- C5. For the report: Trump's retruths with copied counters (L-13). Their engagement belongs to the post he
--     retruthed, not to him. Per year: his posts and engagement, and how much of it is on those retruths.
SELECT d.[year],
       SUM(CAST(f.post_created AS INT)) AS trump_posts,
       SUM(CASE WHEN p.has_copied_counters = 1 THEN CAST(f.post_created AS INT) ELSE 0 END) AS posts_copied,
       SUM(CASE WHEN t.event_type_code IN ('LI','RET','REP') THEN 1 ELSE 0 END) AS engagement,
       SUM(CASE WHEN t.event_type_code IN ('LI','RET','REP') AND p.has_copied_counters = 1 THEN 1 ELSE 0 END) AS engagement_copied
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_DATE_IS       d ON d.date_key       = f.date_key
JOIN Group_ID_21.DIM_POST_IS       p ON p.post_key       = f.post_key
JOIN Group_ID_21.DIM_USER_IS       u ON u.user_key       = f.author_user_key
JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
WHERE u.user_id = 27 AND f.date_key <> -1
GROUP BY d.[year]
ORDER BY d.[year];

-- C6. What the date filters leave out: engagement on Trump's posts with the unknown date, by the year his post
--     was created; and his posts in the warehouse without any server event (his ARFF posts, D6).
SELECT dp.[year] AS post_year,
       COUNT(*) AS engagement_unknown_date
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_POST_IS       p  ON p.post_key       = f.post_key
JOIN Group_ID_21.DIM_DATE_IS       dp ON dp.date_key      = p.created_date_key
JOIN Group_ID_21.DIM_USER_IS       u  ON u.user_key       = f.author_user_key
JOIN Group_ID_21.DIM_EVENT_TYPE_IS t  ON t.event_type_key = f.event_type_key
WHERE u.user_id = 27 AND f.date_key = -1 AND t.event_type_code IN ('LI','RET','REP')
GROUP BY dp.[year]
ORDER BY dp.[year];

WITH with_events AS (
  SELECT DISTINCT f.post_key
  FROM Group_ID_21.FACT_EVENTS_IS f
  JOIN Group_ID_21.DIM_USER_IS u ON u.user_key = f.author_user_key
  WHERE u.user_id = 27
)
SELECT p.post_source, p.scrape_year,
       COUNT(*) AS trump_posts_in_warehouse,
       COUNT(e.post_key) AS with_server_events
FROM Group_ID_21.DIM_POST_IS p
JOIN Group_ID_21.DIM_USER_IS u ON u.user_key = p.author_user_key
LEFT JOIN with_events e ON e.post_key = p.post_key
WHERE u.user_id = 27
GROUP BY p.post_source, p.scrape_year
ORDER BY p.post_source, p.scrape_year;

-- C7. What Trump did as a user (the acting user): per year and event type, first time or repeat, how many distinct
--     posts, and whether the posts are his own.
SELECT d.[year], t.event_type_code,
       COUNT(*) AS events,
       SUM(CASE WHEN f.is_repeat = 0 THEN 1 ELSE 0 END) AS first_time,
       COUNT(DISTINCT f.post_key) AS distinct_posts,
       SUM(CASE WHEN ua.user_id = 27 THEN 1 ELSE 0 END) AS on_his_own_posts
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_DATE_IS       d  ON d.date_key       = f.date_key
JOIN Group_ID_21.DIM_USER_IS       uc ON uc.user_key      = f.actor_user_key
JOIN Group_ID_21.DIM_USER_IS       ua ON ua.user_key      = f.author_user_key
JOIN Group_ID_21.DIM_EVENT_TYPE_IS t  ON t.event_type_key = f.event_type_key
WHERE uc.user_id = 27 AND f.date_key <> -1
GROUP BY d.[year], t.event_type_code
ORDER BY d.[year], t.event_type_code;

-- C8. What Trump posted about, month by month in 2022: his posts per month and category.
SELECT d.month_key, cat.category_name, COUNT(*) AS trump_posts
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_DATE_IS     d   ON d.date_key       = f.date_key
JOIN Group_ID_21.DIM_CATEGORY_IS cat ON cat.category_key = f.category_key
JOIN Group_ID_21.DIM_USER_IS     u   ON u.user_key       = f.author_user_key
WHERE f.post_created = 1 AND u.user_id = 27 AND d.[year] = 2022
GROUP BY d.month_key, cat.category_name
ORDER BY d.month_key, trump_posts DESC;

-- C9. The cards: likes per post on Trump's posts and on all posts, per year (the cube's Likes per Post).
SELECT d.[year],
       CAST(1.0 * SUM(CASE WHEN u.user_id = 27 AND t.event_type_code = 'LI' THEN 1 ELSE 0 END)
            / NULLIF(SUM(CASE WHEN u.user_id = 27 THEN CAST(f.post_created AS INT) ELSE 0 END), 0) AS DECIMAL(12,2))
            AS trump_likes_per_post,
       CAST(1.0 * SUM(CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END)
            / NULLIF(SUM(CAST(f.post_created AS INT)), 0) AS DECIMAL(12,2)) AS all_likes_per_post
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_DATE_IS       d ON d.date_key       = f.date_key
JOIN Group_ID_21.DIM_USER_IS       u ON u.user_key       = f.author_user_key
JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
WHERE f.date_key <> -1
GROUP BY d.[year]
ORDER BY d.[year];

-- C10. With and without repeats (D4b): Trump's likes per post against all users', the ratio between them, and his
--      share of all engagement, per year. Posts are the same in both readings (post_created = 1 is never a repeat).
--      The dashboard's tables "with repeats" and "without repeats" (Flags > Repeat = First time).
WITH y AS (
  SELECT d.[year],
         SUM(CASE WHEN u.user_id = 27 THEN CAST(f.post_created AS INT) ELSE 0 END) AS trump_posts,
         SUM(CAST(f.post_created AS INT)) AS all_posts,
         SUM(CASE WHEN u.user_id = 27 AND t.event_type_code = 'LI' THEN 1 ELSE 0 END) AS trump_likes,
         SUM(CASE WHEN u.user_id = 27 AND t.event_type_code = 'LI' AND f.is_repeat = 0 THEN 1 ELSE 0 END) AS trump_likes_norep,
         SUM(CASE WHEN t.event_type_code = 'LI' THEN 1 ELSE 0 END) AS all_likes,
         SUM(CASE WHEN t.event_type_code = 'LI' AND f.is_repeat = 0 THEN 1 ELSE 0 END) AS all_likes_norep,
         SUM(CASE WHEN u.user_id = 27 AND t.event_type_code IN ('LI','RET','REP') THEN 1 ELSE 0 END) AS trump_eng,
         SUM(CASE WHEN u.user_id = 27 AND t.event_type_code IN ('LI','RET','REP') AND f.is_repeat = 0 THEN 1 ELSE 0 END) AS trump_eng_norep,
         SUM(CASE WHEN t.event_type_code IN ('LI','RET','REP') THEN 1 ELSE 0 END) AS all_eng,
         SUM(CASE WHEN t.event_type_code IN ('LI','RET','REP') AND f.is_repeat = 0 THEN 1 ELSE 0 END) AS all_eng_norep
  FROM Group_ID_21.FACT_EVENTS_IS f
  JOIN Group_ID_21.DIM_DATE_IS       d ON d.date_key       = f.date_key
  JOIN Group_ID_21.DIM_USER_IS       u ON u.user_key       = f.author_user_key
  JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
  WHERE f.date_key <> -1
  GROUP BY d.[year]
)
SELECT [year], trump_posts, trump_eng, trump_eng_norep,
       CAST(1.0 * trump_likes       / NULLIF(trump_posts, 0) AS DECIMAL(12,2)) AS trump_likes_per_post,
       CAST(1.0 * all_likes         / NULLIF(all_posts, 0)   AS DECIMAL(12,2)) AS all_likes_per_post,
       CAST((1.0 * trump_likes / NULLIF(trump_posts, 0)) / NULLIF(1.0 * all_likes / NULLIF(all_posts, 0), 0) AS DECIMAL(8,1)) AS ratio,
       CAST(1.0 * trump_likes_norep / NULLIF(trump_posts, 0) AS DECIMAL(12,2)) AS trump_likes_per_post_norep,
       CAST(1.0 * all_likes_norep   / NULLIF(all_posts, 0)   AS DECIMAL(12,2)) AS all_likes_per_post_norep,
       CAST((1.0 * trump_likes_norep / NULLIF(trump_posts, 0)) / NULLIF(1.0 * all_likes_norep / NULLIF(all_posts, 0), 0) AS DECIMAL(8,1)) AS ratio_norep,
       CAST(100.0 * trump_eng       / NULLIF(all_eng, 0)       AS DECIMAL(6,2)) AS trump_share_of_engagement_pct,
       CAST(100.0 * trump_eng_norep / NULLIF(all_eng_norep, 0) AS DECIMAL(6,2)) AS trump_share_of_engagement_norep_pct
FROM y
ORDER BY [year];
