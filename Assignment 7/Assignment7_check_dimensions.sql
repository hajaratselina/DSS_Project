-- =====================================================================
-- Assignment 7 · check after Load_Dimensions.dtsx (read-only), schema v6
-- Part 1: the _IS dimensions come from the same CSVs as the _python ones
-- (Assignment 5), so the two copies must be identical:
-- rows_python = rows_IS and 0 rows only in one of them.
-- Expected rows: DIM_DATE 1,691 · DIM_TIME 25 · DIM_EVENT_TYPE 4 ·
-- DIM_CATEGORY 15 · DIM_FLAGS 16 · DIM_USER 487,297 · DIM_POST 929,592.
-- Part 2: the values that are new in v6 (DECISION_LOG.md L-03, L-07 to
-- L-10). Every column of part 2 must be 0 unless its comment says otherwise.
-- =====================================================================
USE Group_ID_21_DB;
GO

-- D1. _IS = _python, table by table
SELECT 'DIM_DATE' AS table_name,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_DATE_python) AS rows_python,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_DATE_IS)     AS rows_IS,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_DATE_python EXCEPT SELECT * FROM Group_ID_21.DIM_DATE_IS) d) AS only_in_python,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_DATE_IS EXCEPT SELECT * FROM Group_ID_21.DIM_DATE_python) d) AS only_in_IS
UNION ALL
SELECT 'DIM_TIME' AS table_name,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_TIME_python) AS rows_python,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_TIME_IS)     AS rows_IS,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_TIME_python EXCEPT SELECT * FROM Group_ID_21.DIM_TIME_IS) d) AS only_in_python,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_TIME_IS EXCEPT SELECT * FROM Group_ID_21.DIM_TIME_python) d) AS only_in_IS
UNION ALL
SELECT 'DIM_EVENT_TYPE' AS table_name,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_EVENT_TYPE_python) AS rows_python,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_EVENT_TYPE_IS)     AS rows_IS,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_EVENT_TYPE_python EXCEPT SELECT * FROM Group_ID_21.DIM_EVENT_TYPE_IS) d) AS only_in_python,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_EVENT_TYPE_IS EXCEPT SELECT * FROM Group_ID_21.DIM_EVENT_TYPE_python) d) AS only_in_IS
UNION ALL
SELECT 'DIM_CATEGORY' AS table_name,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_CATEGORY_python) AS rows_python,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_CATEGORY_IS)     AS rows_IS,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_CATEGORY_python EXCEPT SELECT * FROM Group_ID_21.DIM_CATEGORY_IS) d) AS only_in_python,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_CATEGORY_IS EXCEPT SELECT * FROM Group_ID_21.DIM_CATEGORY_python) d) AS only_in_IS
UNION ALL
SELECT 'DIM_FLAGS' AS table_name,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_FLAGS_python) AS rows_python,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_FLAGS_IS)     AS rows_IS,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_FLAGS_python EXCEPT SELECT * FROM Group_ID_21.DIM_FLAGS_IS) d) AS only_in_python,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_FLAGS_IS EXCEPT SELECT * FROM Group_ID_21.DIM_FLAGS_python) d) AS only_in_IS
UNION ALL
SELECT 'DIM_USER' AS table_name,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_USER_python) AS rows_python,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_USER_IS)     AS rows_IS,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_USER_python EXCEPT SELECT * FROM Group_ID_21.DIM_USER_IS) d) AS only_in_python,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_USER_IS EXCEPT SELECT * FROM Group_ID_21.DIM_USER_python) d) AS only_in_IS
UNION ALL
SELECT 'DIM_POST' AS table_name,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_POST_python) AS rows_python,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_POST_IS)     AS rows_IS,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_POST_python EXCEPT SELECT * FROM Group_ID_21.DIM_POST_IS) d) AS only_in_python,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_POST_IS EXCEPT SELECT * FROM Group_ID_21.DIM_POST_python) d) AS only_in_IS;
GO

-- D2. DIM_DATE: quarter_key = YYYYQ, season_key = season_year*10 + 1..4 (L-08)
SELECT COUNT(*) AS dates,                                                          -- 1,690 (without -1)
       SUM(CASE WHEN quarter_key <> year * 10 + quarter THEN 1 ELSE 0 END) AS bad_quarter_key,
       SUM(CASE WHEN season_key <> season_year * 10
                    + CASE season WHEN 'Winter' THEN 1 WHEN 'Spring' THEN 2 WHEN 'Summer' THEN 3 WHEN 'Autumn' THEN 4 END
                THEN 1 ELSE 0 END)                                              AS bad_season_key,
       SUM(CASE WHEN season_year <> year + CASE WHEN month = 12 THEN 1 ELSE 0 END THEN 1 ELSE 0 END) AS bad_season_year,
       SUM(CASE WHEN date_key <> YEAR(full_date) * 10000 + MONTH(full_date) * 100 + DAY(full_date) THEN 1 ELSE 0 END) AS bad_date_key,
       MIN(full_date) AS first_day,                                                -- 2022-02-07
       MAX(full_date) AS last_day                                                  -- 2026-09-23
FROM Group_ID_21.DIM_DATE_IS
WHERE date_key <> -1;
GO

-- D3. DIM_TIME: part_of_day nested in day_night (L-03); 24 hours plus -1
SELECT time_key, hour_label, day_night, part_of_day
FROM Group_ID_21.DIM_TIME_IS
ORDER BY time_key;
SELECT SUM(CASE WHEN (day_night = 'Night' AND part_of_day <> 'Night') OR (day_night <> 'Night' AND part_of_day = 'Night') THEN 1 ELSE 0 END) AS part_not_nested,
       SUM(CASE WHEN part_of_day <> CASE WHEN hour >= 20 OR hour < 8 THEN 'Night'
                                         WHEN hour < 12 THEN 'Morning'
                                         WHEN hour < 16 THEN 'Afternoon' ELSE 'Evening' END
                THEN 1 ELSE 0 END) AS wrong_part
FROM Group_ID_21.DIM_TIME_IS
WHERE time_key <> -1;
GO

-- D4. DIM_FLAGS: keys 0-15, each once, key = the flag formula (L-09)
SELECT COUNT(*)                     AS flag_rows,                                  -- 16
       COUNT(DISTINCT flags_key)    AS distinct_keys,                              -- 16
       MIN(flags_key)               AS min_key,                                    -- 0
       MAX(flags_key)               AS max_key,                                    -- 15
       SUM(CASE WHEN flags_key <> CAST(is_repeat AS INT) + 2 * CAST(dominant_post AS INT)
                                 + 4 * CAST(post_created AS INT) + 8 * CAST(media_known AS INT)
                THEN 1 ELSE 0 END)  AS bad_key
FROM Group_ID_21.DIM_FLAGS_IS;
GO

-- D5. DIM_USER: accounts linked by same_account_as (W5, L-10)
--     Exact usernames (binary collation), as Assignment 4 compares them.
WITH named AS (
    SELECT user_id, username COLLATE Latin1_General_BIN2 AS uname, same_account_as
    FROM Group_ID_21.DIM_USER_IS
    WHERE user_id IS NOT NULL AND username IS NOT NULL
), shared AS (
    SELECT uname, MIN(user_id) AS lowest_id, COUNT(*) AS ids
    FROM named GROUP BY uname HAVING COUNT(*) > 1
)
SELECT (SELECT COUNT(*) FROM shared)                                   AS usernames_shared,      -- 78
       (SELECT SUM(ids) FROM shared)                                   AS ids_under_them,        -- 204 (the 4 twin pairs included)
       (SELECT COUNT(*) FROM named WHERE same_account_as IS NOT NULL)  AS ids_linked,            -- 126 (204 - 78), Assignment 4 prints the same
       (SELECT COUNT(*) FROM named n JOIN shared s ON s.uname = n.uname
         WHERE n.user_id <> s.lowest_id AND (n.same_account_as IS NULL OR n.same_account_as <> s.lowest_id)) AS link_missing_or_wrong,
       (SELECT COUNT(*) FROM named n LEFT JOIN shared s ON s.uname = n.uname
         WHERE n.same_account_as IS NOT NULL AND (s.uname IS NULL OR n.user_id = s.lowest_id)) AS link_without_shared_name;
GO

-- D6. DIM_POST: a known creation time has its US Eastern date and hour (L-07)
--     (sample of 1 post in 100; created_at is UTC)
SELECT COUNT(*) AS compared,
       SUM(CASE WHEN created_date_key <> CONVERT(INT, CONVERT(CHAR(8), CAST(created_at AT TIME ZONE 'UTC' AT TIME ZONE 'Eastern Standard Time' AS DATE), 112))
                THEN 1 ELSE 0 END) AS bad_created_date_key,
       SUM(CASE WHEN created_time_key <> DATEPART(HOUR, created_at AT TIME ZONE 'UTC' AT TIME ZONE 'Eastern Standard Time')
                THEN 1 ELSE 0 END) AS bad_created_time_key,
       (SELECT COUNT(*) FROM Group_ID_21.DIM_POST_IS WHERE created_at IS NULL AND post_key <> -1
          AND (created_date_key <> -1 OR created_time_key <> -1)) AS no_time_but_key
FROM Group_ID_21.DIM_POST_IS
WHERE created_at IS NOT NULL AND post_key % 100 = 0;
GO
