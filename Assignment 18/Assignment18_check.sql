-- Assignment 18 · SQL check of the MDX (database Group_ID_21_DB, _IS tables). Read-only.
-- season_key - 10 = the same season a year earlier (season_year*10 + season, L-08).
-- Expected: 46 rows, equal to Assignment18_query.mdx.
WITH s AS (
  SELECT d.season_key, d.season, d.season_year, c.category_name, COUNT(*) AS likes
  FROM Group_ID_21.FACT_EVENTS_IS f
  JOIN Group_ID_21.DIM_DATE_IS       d ON d.date_key       = f.date_key
  JOIN Group_ID_21.DIM_CATEGORY_IS   c ON c.category_key   = f.category_key
  JOIN Group_ID_21.DIM_EVENT_TYPE_IS e ON e.event_type_key = f.event_type_key
  WHERE e.event_type_name = 'like' AND f.date_key <> -1 AND f.category_key <> -1
  GROUP BY d.season_key, d.season, d.season_year, c.category_name
),
a AS (
  SELECT season_key, AVG(CAST(likes AS FLOAT)) AS avg_likes
  FROM s GROUP BY season_key
)
SELECT s.season, s.season_year, s.category_name, s.likes,
       a.avg_likes AS avg_likes_previous_season,
       CAST(100.0 * (s.likes - a.avg_likes) / a.avg_likes AS DECIMAL(10,2)) AS increase_pct
FROM s
JOIN a ON a.season_key = s.season_key - 10
WHERE s.likes > a.avg_likes
ORDER BY s.season_key, s.category_name;