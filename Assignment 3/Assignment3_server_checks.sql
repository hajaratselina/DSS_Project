-- =====================================================================
-- Assignment 3 · server checks on ProjectAdditionalData2627.dbo.events
-- Read-only. Each block returns one small grid (Q1 ... Q7).
-- The table has 39.5 M rows: the whole script may take a few minutes.
-- =====================================================================
USE ProjectAdditionalData2627;
GO

-- Q1. Keys: is event_id unique, and how many posts and users appear?
SELECT COUNT_BIG(*)                AS events,
       COUNT_BIG(DISTINCT event_id) AS distinct_event_ids,
       MIN(event_id) AS min_event_id, MAX(event_id) AS max_event_id,
       COUNT_BIG(DISTINCT truth_id) AS distinct_truth_ids,
       COUNT_BIG(DISTINCT user_id)  AS distinct_users
FROM dbo.events;

-- Q2. Creation events: one per post? Posts with events but no creation event?
WITH per_post AS (
    SELECT truth_id,
           SUM(CASE WHEN CAST(event_type AS varchar(10)) = 'CR' THEN 1 ELSE 0 END) AS cr,
           COUNT_BIG(*) AS events
    FROM dbo.events
    GROUP BY truth_id
)
SELECT COUNT_BIG(*)                                   AS posts,
       SUM(CASE WHEN cr = 0 THEN 1 ELSE 0 END)        AS posts_without_cr,
       SUM(CASE WHEN cr = 1 THEN 1 ELSE 0 END)        AS posts_with_one_cr,
       SUM(CASE WHEN cr > 1 THEN 1 ELSE 0 END)        AS posts_with_several_cr,
       MAX(events)                                    AS max_events_one_post
FROM per_post;

-- Q3. Is there a dominant post on the server? Top 10 posts by events, with their share
SELECT TOP 10 truth_id,
       COUNT_BIG(*) AS events,
       CAST(100.0 * COUNT_BIG(*) / SUM(COUNT_BIG(*)) OVER () AS DECIMAL(6,3)) AS pct_of_all,
       SUM(CASE WHEN CAST(event_type AS varchar(10)) = 'LI' THEN 1 ELSE 0 END) AS likes,
       MIN([timestamp]) AS first_event
FROM dbo.events
GROUP BY truth_id
ORDER BY events DESC;

-- Q4. Repeats: the same (type, post, known user) more than once
WITH g AS (
    SELECT CAST(event_type AS varchar(10)) AS event_type, truth_id, user_id, COUNT_BIG(*) AS n
    FROM dbo.events
    WHERE user_id <> -1
    GROUP BY CAST(event_type AS varchar(10)), truth_id, user_id
)
SELECT event_type,
       SUM(n)                                   AS events_known_user,
       SUM(CASE WHEN n > 1 THEN n - 1 ELSE 0 END) AS repeat_events,
       CAST(100.0 * SUM(CASE WHEN n > 1 THEN n - 1 ELSE 0 END) / SUM(n) AS DECIMAL(6,2)) AS pct_repeats,
       MAX(n)                                   AS max_same_triple
FROM g
GROUP BY event_type
ORDER BY event_type;

-- Q5. Placeholder times: the cap, exact midnight, last second of the day, whole seconds
SELECT CAST(event_type AS varchar(10)) AS event_type,
       COUNT_BIG(*) AS events,
       SUM(CASE WHEN [timestamp] = '2024-10-29T00:00:00' THEN 1 ELSE 0 END)                    AS at_cap,
       SUM(CASE WHEN CAST([timestamp] AS time) = '00:00:00' THEN 1 ELSE 0 END)                 AS exact_midnight,
       SUM(CASE WHEN CAST([timestamp] AS time) >= '23:59:59' THEN 1 ELSE 0 END)                AS last_second,
       SUM(CASE WHEN DATEPART(millisecond, [timestamp]) = 0 THEN 1 ELSE 0 END)                 AS whole_seconds,
       SUM(CASE WHEN DATEPART(second, [timestamp]) = 0
                 AND DATEPART(millisecond, [timestamp]) = 0 THEN 1 ELSE 0 END)                 AS whole_minutes
FROM dbo.events
GROUP BY CAST(event_type AS varchar(10))
ORDER BY event_type;

-- Q6. Hours of the day (UTC as stored): flat or not? (Assignment 8)
SELECT DATEPART(hour, [timestamp]) AS hour,
       COUNT_BIG(*) AS events,
       SUM(CASE WHEN CAST(event_type AS varchar(10)) = 'CR' THEN 1 ELSE 0 END) AS creations,
       SUM(CASE WHEN CAST(event_type AS varchar(10)) = 'LI' THEN 1 ELSE 0 END) AS likes
FROM dbo.events
GROUP BY DATEPART(hour, [timestamp])
ORDER BY hour;

-- Q7. Events before the creation of their post (time order), by type and how early
WITH cr AS (
    SELECT truth_id, MIN([timestamp]) AS created
    FROM dbo.events
    WHERE CAST(event_type AS varchar(10)) = 'CR'
    GROUP BY truth_id
)
SELECT CAST(e.event_type AS varchar(10)) AS event_type,
       COUNT_BIG(*) AS events_with_cr,
       SUM(CASE WHEN e.[timestamp] < c.created THEN 1 ELSE 0 END) AS before_creation,
       SUM(CASE WHEN e.[timestamp] < DATEADD(hour, -6, c.created) THEN 1 ELSE 0 END) AS more_than_6h_before,
       SUM(CASE WHEN CAST(e.[timestamp] AS date) < CAST(c.created AS date) THEN 1 ELSE 0 END) AS earlier_day
FROM dbo.events e
JOIN cr c ON c.truth_id = e.truth_id
WHERE CAST(e.event_type AS varchar(10)) <> 'CR'
GROUP BY CAST(e.event_type AS varchar(10))
ORDER BY event_type;
GO
