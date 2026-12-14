-- Assignment 19: SQL check of the MDX
-- Read-only
-- C1 = Q1 of Assignment19_query.mdx, C2 = Q2, C3 = Q3, C4 = Q4
-- C5 and C6 are for the report only (cube can't do them)
-- Posts = SUM(post_created) (L2). Engagement = events of type LI, RET or REP
-- A year's totals are over every category, the Unknown one included, like the All member in the cube

-- C1. Posts, engagement, shares and index per known year and category (Q1)
WITH cell AS (
  SELECT d.[year], c.category_key, c.category_name,
         SUM(CAST(f.post_created AS INT)) AS posts,
         SUM(CASE WHEN t.event_type_code IN ('LI','RET','REP') THEN 1 ELSE 0 END) AS engagement
  FROM Group_ID_21.FACT_EVENTS_IS f
  JOIN Group_ID_21.DIM_DATE_IS       d ON d.date_key       = f.date_key
  JOIN Group_ID_21.DIM_CATEGORY_IS   c ON c.category_key   = f.category_key
  JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
  WHERE f.date_key <> -1
  GROUP BY d.[year], c.category_key, c.category_name
), yr AS (
  SELECT [year], category_key, category_name, posts, engagement,
         SUM(posts)      OVER (PARTITION BY [year]) AS year_posts,
         SUM(engagement) OVER (PARTITION BY [year]) AS year_engagement
  FROM cell
)
SELECT [year], category_name, posts, engagement,
       CAST(1.0 * engagement / NULLIF(posts, 0) AS DECIMAL(12,2))                      AS engagement_per_post,
       CAST(100.0 * posts / NULLIF(year_posts, 0) AS DECIMAL(6,2))                     AS post_share_pct,
       CAST(100.0 * engagement / NULLIF(year_engagement, 0) AS DECIMAL(6,2))           AS engagement_share_pct,
       CAST((1.0 * engagement / NULLIF(year_engagement, 0))
          / NULLIF(1.0 * posts / NULLIF(year_posts, 0), 0) AS DECIMAL(8,2))            AS engagement_index
FROM yr
WHERE category_key <> -1
ORDER BY [year], engagement_index DESC;

-- C2. The same without repeated events (Q2).
WITH cell AS (
  SELECT d.[year], c.category_key, c.category_name,
         SUM(CAST(f.post_created AS INT)) AS posts,
         SUM(CASE WHEN t.event_type_code IN ('LI','RET','REP') THEN 1 ELSE 0 END) AS engagement
  FROM Group_ID_21.FACT_EVENTS_IS f
  JOIN Group_ID_21.DIM_DATE_IS       d ON d.date_key       = f.date_key
  JOIN Group_ID_21.DIM_CATEGORY_IS   c ON c.category_key   = f.category_key
  JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
  WHERE f.date_key <> -1 AND f.is_repeat = 0
  GROUP BY d.[year], c.category_key, c.category_name
), yr AS (
  SELECT [year], category_key, category_name, posts, engagement,
         SUM(posts)      OVER (PARTITION BY [year]) AS year_posts,
         SUM(engagement) OVER (PARTITION BY [year]) AS year_engagement
  FROM cell
)
SELECT [year], category_name, posts, engagement,
       CAST(1.0 * engagement / NULLIF(posts, 0) AS DECIMAL(12,2))                      AS engagement_per_post,
       CAST(100.0 * posts / NULLIF(year_posts, 0) AS DECIMAL(6,2))                     AS post_share_pct,
       CAST(100.0 * engagement / NULLIF(year_engagement, 0) AS DECIMAL(6,2))           AS engagement_share_pct,
       CAST((1.0 * engagement / NULLIF(year_engagement, 0))
          / NULLIF(1.0 * posts / NULLIF(year_posts, 0), 0) AS DECIMAL(8,2))            AS engagement_index
FROM yr
WHERE category_key <> -1
ORDER BY [year], engagement_index DESC;

-- C3. Totals per year (the Unknown year included) and overall (Q3).
SELECT CASE WHEN GROUPING(d.[year]) = 1 THEN 'All' ELSE CAST(d.[year] AS VARCHAR(10)) END AS [year],
       SUM(CAST(f.post_created AS INT)) AS posts,
       SUM(CASE WHEN t.event_type_code IN ('LI','RET','REP') THEN 1 ELSE 0 END) AS engagement,
       SUM(CASE WHEN t.event_type_code IN ('LI','RET','REP') AND f.is_repeat = 0 THEN 1 ELSE 0 END) AS engagement_first_time,
       COUNT(*) AS events
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_DATE_IS       d ON d.date_key       = f.date_key
JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
GROUP BY ROLLUP(d.[year])
ORDER BY GROUPING(d.[year]), d.[year];

-- C4. Each category's index in 2022, 2023 and 2024 and its change from 2022 to 2024 (Q4).
WITH cell AS (
  SELECT d.[year], c.category_key, c.category_name,
         SUM(CAST(f.post_created AS INT)) AS posts,
         SUM(CASE WHEN t.event_type_code IN ('LI','RET','REP') THEN 1 ELSE 0 END) AS engagement
  FROM Group_ID_21.FACT_EVENTS_IS f
  JOIN Group_ID_21.DIM_DATE_IS       d ON d.date_key       = f.date_key
  JOIN Group_ID_21.DIM_CATEGORY_IS   c ON c.category_key   = f.category_key
  JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
  WHERE f.date_key <> -1
  GROUP BY d.[year], c.category_key, c.category_name
), yr AS (
  SELECT [year], category_key, category_name,
         1.0 * posts / NULLIF(SUM(posts) OVER (PARTITION BY [year]), 0) AS post_share,
         (1.0 * engagement / NULLIF(SUM(engagement) OVER (PARTITION BY [year]), 0))
           / NULLIF(1.0 * posts / NULLIF(SUM(posts) OVER (PARTITION BY [year]), 0), 0) AS idx
  FROM cell
), wide AS (
  SELECT category_name,
         MAX(CASE WHEN [year] = 2022 THEN post_share END) AS ps22,
         MAX(CASE WHEN [year] = 2024 THEN post_share END) AS ps24,
         MAX(CASE WHEN [year] = 2022 THEN idx END) AS i22,
         MAX(CASE WHEN [year] = 2023 THEN idx END) AS i23,
         MAX(CASE WHEN [year] = 2024 THEN idx END) AS i24
  FROM yr
  WHERE category_key <> -1
  GROUP BY category_name
)
SELECT category_name,
       CAST(100 * ps22 AS DECIMAL(6,2)) AS post_share_2022_pct,
       CAST(100 * ps24 AS DECIMAL(6,2)) AS post_share_2024_pct,
       CAST(i22 AS DECIMAL(8,2)) AS index_2022,
       CAST(i23 AS DECIMAL(8,2)) AS index_2023,
       CAST(i24 AS DECIMAL(8,2)) AS index_2024,
       CAST(i24 - i22 AS DECIMAL(8,2)) AS change_2022_to_2024
FROM wide
ORDER BY i24 - i22 DESC;

-- C5. For the report only: C1 without the retruths whose counters were copied from the original (L-13).
--     Their engagement belongs to the original post, so here the posts and the engagement of those
--     retruths are left out. The cube has no flag for this, so it is SQL only.
WITH cell AS (
  SELECT d.[year], c.category_key, c.category_name,
         SUM(CAST(f.post_created AS INT)) AS posts,
         SUM(CASE WHEN t.event_type_code IN ('LI','RET','REP') THEN 1 ELSE 0 END) AS engagement
  FROM Group_ID_21.FACT_EVENTS_IS f
  JOIN Group_ID_21.DIM_DATE_IS       d ON d.date_key       = f.date_key
  JOIN Group_ID_21.DIM_CATEGORY_IS   c ON c.category_key   = f.category_key
  JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
  JOIN Group_ID_21.DIM_POST_IS       p ON p.post_key       = f.post_key
  WHERE f.date_key <> -1 AND p.has_copied_counters = 0
  GROUP BY d.[year], c.category_key, c.category_name
), yr AS (
  SELECT [year], category_key, category_name, posts, engagement,
         SUM(posts)      OVER (PARTITION BY [year]) AS year_posts,
         SUM(engagement) OVER (PARTITION BY [year]) AS year_engagement
  FROM cell
)
SELECT [year], category_name, posts, engagement,
       CAST(1.0 * engagement / NULLIF(posts, 0) AS DECIMAL(12,2))                      AS engagement_per_post,
       CAST((1.0 * engagement / NULLIF(year_engagement, 0))
          / NULLIF(1.0 * posts / NULLIF(year_posts, 0), 0) AS DECIMAL(8,2))            AS engagement_index
FROM yr
WHERE category_key <> -1
ORDER BY [year], engagement_index DESC;

-- C6. For the report only: C1 by the year the post was created instead of the year of the event, so a like given
--     in 2023 on a post of 2022 counts in 2022. The cube has no post dimension (W16), so it is SQL only.
WITH cell AS (
  SELECT d.[year], c.category_key, c.category_name,
         SUM(CAST(f.post_created AS INT)) AS posts,
         SUM(CASE WHEN t.event_type_code IN ('LI','RET','REP') THEN 1 ELSE 0 END) AS engagement
  FROM Group_ID_21.FACT_EVENTS_IS f
  JOIN Group_ID_21.DIM_POST_IS       p ON p.post_key       = f.post_key
  JOIN Group_ID_21.DIM_DATE_IS       d ON d.date_key       = p.created_date_key
  JOIN Group_ID_21.DIM_CATEGORY_IS   c ON c.category_key   = f.category_key
  JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
  WHERE p.created_date_key <> -1
  GROUP BY d.[year], c.category_key, c.category_name
), yr AS (
  SELECT [year], category_key, category_name, posts, engagement,
         SUM(posts)      OVER (PARTITION BY [year]) AS year_posts,
         SUM(engagement) OVER (PARTITION BY [year]) AS year_engagement
  FROM cell
)
SELECT [year], category_name, posts, engagement,
       CAST(1.0 * engagement / NULLIF(posts, 0) AS DECIMAL(12,2))                      AS engagement_per_post,
       CAST((1.0 * engagement / NULLIF(year_engagement, 0))
          / NULLIF(1.0 * posts / NULLIF(year_posts, 0), 0) AS DECIMAL(8,2))            AS engagement_index
FROM yr
WHERE category_key <> -1
ORDER BY [year], engagement_index DESC;
