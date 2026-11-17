-- =====================================================================
-- Assignment 3 · placeholder times on the server, found from the data
-- (instead of assuming that the last timestamp, 2024-10-29 00:00, is a cap).
-- Read-only. The table has 39.5 M rows: allow a few minutes.
-- =====================================================================
USE ProjectAdditionalData2627;
GO

-- P1. The 25 most repeated timestamps (any type), with their types
SELECT TOP 25 [timestamp],
       COUNT_BIG(*) AS events,
       SUM(CASE WHEN CAST(event_type AS varchar(10)) = 'CR'  THEN 1 ELSE 0 END) AS cr,
       SUM(CASE WHEN CAST(event_type AS varchar(10)) = 'LI'  THEN 1 ELSE 0 END) AS li,
       SUM(CASE WHEN CAST(event_type AS varchar(10)) = 'RET' THEN 1 ELSE 0 END) AS ret,
       SUM(CASE WHEN CAST(event_type AS varchar(10)) = 'REP' THEN 1 ELSE 0 END) AS rep
FROM dbo.events
GROUP BY [timestamp]
ORDER BY events DESC;

-- P2. The same, without creation events (CR times are replaced by the post time anyway)
SELECT TOP 25 [timestamp], COUNT_BIG(*) AS events
FROM dbo.events
WHERE CAST(event_type AS varchar(10)) <> 'CR'
GROUP BY [timestamp]
ORDER BY events DESC;

-- P3. How a typical timestamp repeats: distribution of "events per exact timestamp" (non-CR)
WITH t AS (
    SELECT [timestamp], COUNT_BIG(*) AS n
    FROM dbo.events
    WHERE CAST(event_type AS varchar(10)) <> 'CR'
    GROUP BY [timestamp]
)
SELECT CASE WHEN n = 1 THEN '1' WHEN n <= 5 THEN '2-5' WHEN n <= 50 THEN '6-50'
            WHEN n <= 500 THEN '51-500' ELSE 'over 500' END AS events_per_timestamp,
       COUNT_BIG(*) AS timestamps, SUM(n) AS events
FROM t
GROUP BY CASE WHEN n = 1 THEN '1' WHEN n <= 5 THEN '2-5' WHEN n <= 50 THEN '6-50'
              WHEN n <= 500 THEN '51-500' ELSE 'over 500' END
ORDER BY MIN(n);

-- P4. The last 10 distinct timestamps (is the maximum a pile-up or a normal last event?)
SELECT TOP 10 [timestamp], COUNT_BIG(*) AS events
FROM dbo.events
GROUP BY [timestamp]
ORDER BY [timestamp] DESC;
GO
