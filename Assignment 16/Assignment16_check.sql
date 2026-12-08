-- Assignment 16 · check of the MDX results in plain SQL on the server's tables (_IS)
-- Run on the database engine: 131.114.50.57, database Group_ID_21_DB. Read-only.
-- Expected (8 Dec): one row, 2022: media_kb 75,713,536 · media_kb_first_use 54,338,864 · posts 756,489,
-- equal to Q1 and Q2 of Assignment16_query.mdx.
SELECT d.[year],
       SUM(f.media_kb)           AS media_kb,
       SUM(f.media_kb_first_use) AS media_kb_first_use,
       COUNT(*)                  AS posts
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_DATE_IS  d ON d.date_key  = f.date_key
JOIN Group_ID_21.DIM_FLAGS_IS g ON g.flags_key = f.flags_key
WHERE g.media_known = 1 AND f.post_created = 1
GROUP BY d.[year]
ORDER BY d.[year];