-- Assignment 15 · SQL check of Assignment15_query.mdx (database Group_ID_21_DB, _IS tables). Read-only.
-- Run on the database engine: 131.114.50.57, Group_ID_21_DB.
-- Account = same_account_as if set, else the user's own id; the unknown user is account -1
-- (as the cube's Actor > Account, Assignment 14 C8).

-- C1 · One row per month (the unknown date as month -1), then the grand total:
--      events, events without repeats, accounts with events, accounts with first-time events.
--      Equal to Q3 of the MDX.
WITH e AS (
    SELECT d.month_key,
           CASE WHEN u.user_key = -1 THEN CAST(-1 AS BIGINT) ELSE COALESCE(u.same_account_as, u.user_id) END AS account_key,
           f.is_repeat
    FROM Group_ID_21.FACT_EVENTS_IS AS f
    JOIN Group_ID_21.DIM_USER_IS AS u ON u.user_key = f.actor_user_key
    JOIN Group_ID_21.DIM_DATE_IS AS d ON d.date_key = f.date_key
)
SELECT CASE WHEN GROUPING(month_key) = 1 THEN 'All' ELSE CAST(month_key AS VARCHAR(10)) END AS month_key,
       COUNT_BIG(*)                                              AS events,
       SUM(CASE WHEN is_repeat = 0 THEN 1 ELSE 0 END)            AS events_first_time,
       COUNT(DISTINCT account_key)                               AS accounts,
       COUNT(DISTINCT CASE WHEN is_repeat = 0 THEN account_key END) AS accounts_first_time
FROM e
GROUP BY ROLLUP(month_key)
ORDER BY GROUPING(month_key), month_key;
GO

-- C2 · The 5 accounts with the most events in September 2022, with and without repeats. Equal to Q4.
WITH e AS (
    SELECT CASE WHEN u.user_key = -1 THEN CAST(-1 AS BIGINT) ELSE COALESCE(u.same_account_as, u.user_id) END AS account_key,
           f.is_repeat
    FROM Group_ID_21.FACT_EVENTS_IS AS f
    JOIN Group_ID_21.DIM_USER_IS AS u ON u.user_key = f.actor_user_key
    JOIN Group_ID_21.DIM_DATE_IS AS d ON d.date_key = f.date_key
    WHERE d.month_key = 202209
)
SELECT TOP 5 a.account_key,
       CASE WHEN a.account_key = -1 THEN N'Unknown'
            ELSE COALESCE(NULLIF(u.username, N''), N'user ' + CAST(a.account_key AS NVARCHAR(20))) END AS account,
       a.events, a.events_first_time
FROM (SELECT account_key, COUNT_BIG(*) AS events,
             SUM(CASE WHEN is_repeat = 0 THEN 1 ELSE 0 END) AS events_first_time
      FROM e GROUP BY account_key) AS a
LEFT JOIN Group_ID_21.DIM_USER_IS AS u ON u.user_id = a.account_key
ORDER BY a.events DESC;
GO

-- C3 · The rows of Q1: (month, account) pairs with events, over the known months, plus one total
--      row per month; and the months listed. Q1 shows exactly this many rows.
WITH e AS (
    SELECT d.month_key,
           CASE WHEN u.user_key = -1 THEN CAST(-1 AS BIGINT) ELSE COALESCE(u.same_account_as, u.user_id) END AS account_key
    FROM Group_ID_21.FACT_EVENTS_IS AS f
    JOIN Group_ID_21.DIM_USER_IS AS u ON u.user_key = f.actor_user_key
    JOIN Group_ID_21.DIM_DATE_IS AS d ON d.date_key = f.date_key
    WHERE f.date_key <> -1
)
SELECT COUNT_BIG(*) AS account_month_pairs,
       COUNT(DISTINCT month_key) AS months,
       COUNT_BIG(*) + COUNT(DISTINCT month_key) AS q1_rows
FROM (SELECT DISTINCT month_key, account_key FROM e) AS p;
