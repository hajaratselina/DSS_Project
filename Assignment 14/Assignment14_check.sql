-- Assignment 14 · Reference numbers for the cube, in plain SQL on the _IS tables
-- Read-only. Run in SSMS on the database engine (131.114.50.57, Group_ID_21_DB). Each section has its twin with
-- the same number in Assignment14_check.mdx: the cube must return exactly the same numbers.
-- About 5-10 minutes in all (each section reads the 39.5 million fact rows once).
USE Group_ID_21_DB;
GO

-- C1 · Events per event type
SELECT et.event_type_name, COUNT_BIG(*) AS events
FROM Group_ID_21.FACT_EVENTS_IS AS f
JOIN Group_ID_21.DIM_EVENT_TYPE_IS AS et ON et.event_type_key = f.event_type_key
GROUP BY et.event_type_key, et.event_type_name
ORDER BY et.event_type_key;
GO

-- C2 · Events by the post-creation flag (1 = a post's counted creation, L2)
SELECT f.post_created, COUNT_BIG(*) AS events
FROM Group_ID_21.FACT_EVENTS_IS AS f
GROUP BY f.post_created
ORDER BY f.post_created;
GO

-- C3 · Events and posts on realDonaldTrump's posts (author_user_key 19119), per event type
SELECT et.event_type_name, COUNT_BIG(*) AS events, SUM(CAST(f.post_created AS INT)) AS posts
FROM Group_ID_21.FACT_EVENTS_IS AS f
JOIN Group_ID_21.DIM_EVENT_TYPE_IS AS et ON et.event_type_key = f.event_type_key
WHERE f.author_user_key = 19119
GROUP BY et.event_type_key, et.event_type_name
ORDER BY et.event_type_key;
GO

-- C4 · Every measure over the whole cube
-- Expected from the earlier assignments: 39,457,587 events; 1,034,697 creations, 25,345,226 likes,
-- 9,763,673 retruths, 3,313,991 replies; 890,277 posts; media 72.2 GB every use, 51.8 GB each file once (W8 note).
SELECT COUNT_BIG(*)                                                        AS events,
       SUM(CASE WHEN f.event_type_key = 1 THEN 1 ELSE 0 END)               AS creations,
       SUM(CASE WHEN f.event_type_key = 2 THEN 1 ELSE 0 END)               AS likes,
       SUM(CASE WHEN f.event_type_key = 3 THEN 1 ELSE 0 END)               AS retruths,
       SUM(CASE WHEN f.event_type_key = 4 THEN 1 ELSE 0 END)               AS replies,
       SUM(CASE WHEN f.event_type_key IN (2, 3, 4) THEN 1 ELSE 0 END)      AS engagement,
       SUM(CAST(f.post_created AS INT))                                    AS posts,
       CAST(SUM(CASE WHEN f.event_type_key = 2 THEN 1 ELSE 0 END) * 1.0
            / SUM(CAST(f.post_created AS INT)) AS DECIMAL(10,2))           AS likes_per_post,
       SUM(CAST(f.media_count AS BIGINT))                                  AS media_count,
       SUM(CAST(f.media_kb AS BIGINT))                                     AS media_kb,
       SUM(CAST(f.media_kb_first_use AS BIGINT))                           AS media_kb_first_use,
       CAST(SUM(CAST(f.media_kb AS BIGINT)) / 1048576.0 AS DECIMAL(10,2))           AS media_gb,
       CAST(SUM(CAST(f.media_kb_first_use AS BIGINT)) / 1048576.0 AS DECIMAL(10,2)) AS media_gb_first_use
FROM Group_ID_21.FACT_EVENTS_IS AS f;
GO

-- C5 · By year of the event date, US Eastern. Year -1 = the unknown date (L-01).
SELECT d.year,
       COUNT_BIG(*)                                              AS events,
       SUM(CASE WHEN f.event_type_key = 2 THEN 1 ELSE 0 END)     AS likes,
       SUM(CAST(f.post_created AS INT))                          AS posts,
       SUM(CAST(f.media_kb AS BIGINT))                           AS media_kb,
       SUM(CAST(f.media_kb_first_use AS BIGINT))                 AS media_kb_first_use
FROM Group_ID_21.FACT_EVENTS_IS AS f
JOIN Group_ID_21.DIM_DATE_IS AS d ON d.date_key = f.date_key
GROUP BY d.year
ORDER BY d.year;
GO

-- C6 · Events by category and year (the basis of Assignment 17)
SELECT c.category_name, d.year, COUNT_BIG(*) AS events
FROM Group_ID_21.FACT_EVENTS_IS AS f
JOIN Group_ID_21.DIM_DATE_IS AS d     ON d.date_key = f.date_key
JOIN Group_ID_21.DIM_CATEGORY_IS AS c ON c.category_key = f.category_key
GROUP BY c.category_key, c.category_name, d.year
ORDER BY c.category_key, d.year;
GO

-- C7 · Likes by season and category (the basis of Assignment 18)
SELECT d.season_key,
       CASE WHEN d.season_key = -1 THEN N'Unknown' ELSE d.season + N' ' + CAST(d.season_year AS NVARCHAR(4)) END AS season,
       c.category_name, COUNT_BIG(*) AS likes
FROM Group_ID_21.FACT_EVENTS_IS AS f
JOIN Group_ID_21.DIM_DATE_IS AS d     ON d.date_key = f.date_key
JOIN Group_ID_21.DIM_CATEGORY_IS AS c ON c.category_key = f.category_key
WHERE f.event_type_key = 2
GROUP BY d.season_key, d.season, d.season_year, c.category_key, c.category_name
ORDER BY d.season_key, c.category_key;
GO

-- C8 · The 10 accounts with the most events in September 2022, and the month's total (the shape of Assignment 15)
-- Account = same_account_as if set, else the user's own id (W5, L-10); the unknown user is account -1.
WITH acc AS (
    SELECT CASE WHEN u.user_key = -1 THEN CAST(-1 AS BIGINT) ELSE COALESCE(u.same_account_as, u.user_id) END AS account_key,
           f.event_key
    FROM Group_ID_21.FACT_EVENTS_IS AS f
    JOIN Group_ID_21.DIM_USER_IS AS u ON u.user_key = f.actor_user_key
    JOIN Group_ID_21.DIM_DATE_IS AS d ON d.date_key = f.date_key
    WHERE d.month_key = 202209
)
SELECT TOP 10 a.account_key,
       CASE WHEN a.account_key = -1 THEN N'Unknown'
            ELSE COALESCE(NULLIF(u.username, N''), N'user ' + CAST(a.account_key AS NVARCHAR(20))) END AS account, a.events
FROM (SELECT account_key, COUNT_BIG(*) AS events FROM acc GROUP BY account_key) AS a
LEFT JOIN Group_ID_21.DIM_USER_IS AS u ON u.user_id = a.account_key
ORDER BY a.events DESC;
SELECT COUNT_BIG(*) AS events_september_2022
FROM Group_ID_21.FACT_EVENTS_IS AS f
JOIN Group_ID_21.DIM_DATE_IS AS d ON d.date_key = f.date_key
WHERE d.month_key = 202209;
GO

-- C9 · By part of the day and by the repeat flag
SELECT t.day_night, t.part_of_day, COUNT_BIG(*) AS events
FROM Group_ID_21.FACT_EVENTS_IS AS f
JOIN Group_ID_21.DIM_TIME_IS AS t ON t.time_key = f.time_key
GROUP BY t.day_night, t.part_of_day
-- in time order, as the cube's sort keys (Morning, Afternoon, Evening, Night; Unknown last here, first in the cube)
ORDER BY CASE t.part_of_day WHEN N'Morning' THEN 1 WHEN N'Afternoon' THEN 2 WHEN N'Evening' THEN 3 WHEN N'Night' THEN 4 ELSE 5 END;
SELECT f.is_repeat, COUNT_BIG(*) AS events
FROM Group_ID_21.FACT_EVENTS_IS AS f
GROUP BY f.is_repeat
ORDER BY f.is_repeat;
GO

-- C10 · Members of each dimension
-- Expected: 1,691 days, 24 hours + unknown, 487,297 users in 487,171 accounts, 15 categories, 4 event types (and 16 flag combinations).
SELECT (SELECT COUNT(*) FROM Group_ID_21.DIM_DATE_IS)        AS days,
       (SELECT COUNT(*) FROM Group_ID_21.DIM_TIME_IS)        AS hours,
       (SELECT COUNT(*) FROM Group_ID_21.DIM_USER_IS)        AS users,
       (SELECT COUNT(DISTINCT CASE WHEN user_key = -1 THEN CAST(-1 AS BIGINT) ELSE COALESCE(same_account_as, user_id) END)
          FROM Group_ID_21.DIM_USER_IS)                      AS accounts,
       (SELECT COUNT(*) FROM Group_ID_21.DIM_CATEGORY_IS)    AS categories,
       (SELECT COUNT(*) FROM Group_ID_21.DIM_EVENT_TYPE_IS)  AS event_types,
       (SELECT COUNT(*) FROM Group_ID_21.DIM_FLAGS_IS)       AS flag_combinations;
GO
