-- Assignment 20: SQL check of the dashboard
-- Read-only
-- The event: the shooting at Trump's rally on 13 July 2024 (18:11 US Eastern), then the Republican National
-- Convention, 15-18 July. Engagement = likes + retruths + replies (LI, RET, REP), as the cube's Engagement measure.
-- Dates and hours are US Eastern (D2). Events with the unknown date (-1) drop out of every date filter (C6 counts them).
-- C1 = the daily line chart, C2 = the hourly chart, C4 = the category chart, C6 = the cards.
-- C3 and C5 are for the README and the report.

-- C1. Daily likes, retruths, replies and engagement, June-July 2024 (all events too, as in L-04).
SELECT d.full_date,
       SUM(CASE WHEN t.event_type_code = 'LI'  THEN 1 ELSE 0 END) AS likes,
       SUM(CASE WHEN t.event_type_code = 'RET' THEN 1 ELSE 0 END) AS retruths,
       SUM(CASE WHEN t.event_type_code = 'REP' THEN 1 ELSE 0 END) AS replies,
       SUM(CASE WHEN t.event_type_code IN ('LI','RET','REP') THEN 1 ELSE 0 END) AS engagement,
       COUNT(*) AS events
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_DATE_IS       d ON d.date_key       = f.date_key
JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
WHERE f.date_key BETWEEN 20240601 AND 20240731
GROUP BY d.full_date
ORDER BY d.full_date;

-- C2. Engagement by hour on 12, 13 and 14 July 2024, one column per day.
SELECT h.[hour],
       SUM(CASE WHEN f.date_key = 20240712 THEN 1 ELSE 0 END) AS jul_12,
       SUM(CASE WHEN f.date_key = 20240713 THEN 1 ELSE 0 END) AS jul_13,
       SUM(CASE WHEN f.date_key = 20240714 THEN 1 ELSE 0 END) AS jul_14
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_TIME_IS       h ON h.time_key       = f.time_key
JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
WHERE f.date_key IN (20240712, 20240713, 20240714)
  AND t.event_type_code IN ('LI','RET','REP')
GROUP BY h.[hour]
ORDER BY h.[hour];

-- C3. Is the drop at 20:00 part of the data? Average engagement per hour over every day of June-July 2024
--     except 13-14 July, and on how many of those days the hour has less engagement than the hour before.
--     20:00 US Eastern is 00:00 UTC (daylight saving time).
WITH per_day_hour AS (
  SELECT f.date_key, h.[hour], COUNT(*) AS engagement
  FROM Group_ID_21.FACT_EVENTS_IS f
  JOIN Group_ID_21.DIM_TIME_IS       h ON h.time_key       = f.time_key
  JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
  WHERE f.date_key BETWEEN 20240601 AND 20240731
    AND f.date_key NOT IN (20240713, 20240714)
    AND t.event_type_code IN ('LI','RET','REP')
  GROUP BY f.date_key, h.[hour]
), with_prev AS (
  SELECT date_key, [hour], engagement,
         LAG(engagement) OVER (PARTITION BY date_key ORDER BY [hour]) AS prev_hour
  FROM per_day_hour
)
SELECT [hour],
       COUNT(*) AS days,
       CAST(AVG(1.0 * engagement) AS DECIMAL(10,1)) AS avg_engagement,
       SUM(CASE WHEN engagement < prev_hour THEN 1 ELSE 0 END) AS days_below_previous_hour
FROM with_prev
GROUP BY [hour]
ORDER BY [hour];

-- C4. Each category's share of the day's engagement, 29 June - 21 July 2024 (the 100% stacked chart).
WITH cell AS (
  SELECT d.full_date, c.category_name, COUNT(*) AS engagement
  FROM Group_ID_21.FACT_EVENTS_IS f
  JOIN Group_ID_21.DIM_DATE_IS       d ON d.date_key       = f.date_key
  JOIN Group_ID_21.DIM_CATEGORY_IS   c ON c.category_key   = f.category_key
  JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
  WHERE f.date_key BETWEEN 20240629 AND 20240721
    AND t.event_type_code IN ('LI','RET','REP')
  GROUP BY d.full_date, c.category_name
)
SELECT full_date, category_name, engagement,
       CAST(100.0 * engagement / SUM(engagement) OVER (PARTITION BY full_date) AS DECIMAL(6,2)) AS share_pct
FROM cell
ORDER BY full_date, category_name;

-- C5. For the report: each category's share of engagement in the two weeks before (29 June - 12 July) and in the
--     week of the event (13-19 July), and the change in percentage points, biggest rise first.
WITH cell AS (
  SELECT c.category_name,
         SUM(CASE WHEN f.date_key BETWEEN 20240629 AND 20240712 THEN 1 ELSE 0 END) AS before_eng,
         SUM(CASE WHEN f.date_key BETWEEN 20240713 AND 20240719 THEN 1 ELSE 0 END) AS week_eng
  FROM Group_ID_21.FACT_EVENTS_IS f
  JOIN Group_ID_21.DIM_CATEGORY_IS   c ON c.category_key   = f.category_key
  JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
  WHERE f.date_key BETWEEN 20240629 AND 20240719
    AND t.event_type_code IN ('LI','RET','REP')
  GROUP BY c.category_name
), shares AS (
  SELECT category_name, before_eng, week_eng,
         100.0 * before_eng / SUM(before_eng) OVER () AS before_pct,
         100.0 * week_eng   / SUM(week_eng)   OVER () AS week_pct
  FROM cell
)
SELECT category_name, before_eng, week_eng,
       CAST(before_pct AS DECIMAL(6,2)) AS share_before_pct,
       CAST(week_pct AS DECIMAL(6,2)) AS share_week_pct,
       CAST(week_pct - before_pct AS DECIMAL(6,2)) AS change_points
FROM shares
ORDER BY week_pct - before_pct DESC;

-- C6. The cards: engagement in the week of the event against the average of the two weeks before, and the events
--     left out because their date is unknown (all of them, and those on posts created 13-19 July).
SELECT
  SUM(CASE WHEN f.date_key BETWEEN 20240713 AND 20240719 THEN 1 ELSE 0 END) AS week_engagement,
  CAST(SUM(CASE WHEN f.date_key BETWEEN 20240629 AND 20240712 THEN 1 ELSE 0 END) / 2.0 AS DECIMAL(12,1))
       AS avg_week_before,
  CAST(100.0 * SUM(CASE WHEN f.date_key BETWEEN 20240713 AND 20240719 THEN 1 ELSE 0 END)
       / (SUM(CASE WHEN f.date_key BETWEEN 20240629 AND 20240712 THEN 1 ELSE 0 END) / 2.0) - 100 AS DECIMAL(8,2))
       AS change_pct,
  SUM(CASE WHEN f.date_key = -1 THEN 1 ELSE 0 END) AS unknown_date_all,
  SUM(CASE WHEN f.date_key = -1 AND p.created_date_key BETWEEN 20240713 AND 20240719 THEN 1 ELSE 0 END)
       AS unknown_date_on_week_posts
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN Group_ID_21.DIM_POST_IS       p ON p.post_key       = f.post_key
JOIN Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
WHERE t.event_type_code IN ('LI','RET','REP');
