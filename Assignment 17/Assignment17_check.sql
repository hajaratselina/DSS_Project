-- Assignment 17 · SQL check of the MDX (database Group_ID_21_DB, _IS tables). Read-only.
-- Expected: 42 rows (14 categories x 2022-2024), equal to Assignment17_query.mdx.
WITH t AS (
  SELECT c.category_name, d.[year], COUNT(*) AS events
  FROM Group_ID_21.FACT_EVENTS_IS f
  JOIN Group_ID_21.DIM_DATE_IS     d ON d.date_key     = f.date_key
  JOIN Group_ID_21.DIM_CATEGORY_IS c ON c.category_key = f.category_key
  WHERE f.date_key <> -1 AND f.category_key <> -1
  GROUP BY c.category_name, d.[year]
)
SELECT a.category_name, a.[year], a.events,
       b.events AS events_previous_year,
       CAST(100.0 * (a.events - b.events) / b.events AS DECIMAL(10,2)) AS change_pct
FROM t a
LEFT JOIN t b ON b.category_name = a.category_name AND b.[year] = a.[year] - 1
ORDER BY a.category_name, a.[year];