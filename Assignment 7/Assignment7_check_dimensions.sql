-- =====================================================================
-- Assignment 7 · check after Load_Dimensions.dtsx (read-only)
-- The _IS dimensions come from the same CSVs as the _python ones
-- (Assignment 5), so the two copies must be identical:
-- rows_python = rows_IS and 0 rows only in one of them.
-- =====================================================================
USE Group_ID_21_DB;
GO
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
SELECT 'DIM_USER' AS table_name,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_USER_python) AS rows_python,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_USER_IS)     AS rows_IS,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_USER_python EXCEPT SELECT * FROM Group_ID_21.DIM_USER_IS) d) AS only_in_python,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_USER_IS EXCEPT SELECT * FROM Group_ID_21.DIM_USER_python) d) AS only_in_IS
UNION ALL
SELECT 'DIM_MEDIA' AS table_name,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_MEDIA_python) AS rows_python,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_MEDIA_IS)     AS rows_IS,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_MEDIA_python EXCEPT SELECT * FROM Group_ID_21.DIM_MEDIA_IS) d) AS only_in_python,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_MEDIA_IS EXCEPT SELECT * FROM Group_ID_21.DIM_MEDIA_python) d) AS only_in_IS
UNION ALL
SELECT 'DIM_HASHTAG' AS table_name,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_HASHTAG_python) AS rows_python,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_HASHTAG_IS)     AS rows_IS,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_HASHTAG_python EXCEPT SELECT * FROM Group_ID_21.DIM_HASHTAG_IS) d) AS only_in_python,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_HASHTAG_IS EXCEPT SELECT * FROM Group_ID_21.DIM_HASHTAG_python) d) AS only_in_IS
UNION ALL
SELECT 'DIM_POST' AS table_name,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_POST_python) AS rows_python,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.DIM_POST_IS)     AS rows_IS,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_POST_python EXCEPT SELECT * FROM Group_ID_21.DIM_POST_IS) d) AS only_in_python,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.DIM_POST_IS EXCEPT SELECT * FROM Group_ID_21.DIM_POST_python) d) AS only_in_IS
UNION ALL
SELECT 'BRIDGE_POST_MEDIA' AS table_name,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.BRIDGE_POST_MEDIA_python) AS rows_python,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.BRIDGE_POST_MEDIA_IS)     AS rows_IS,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.BRIDGE_POST_MEDIA_python EXCEPT SELECT * FROM Group_ID_21.BRIDGE_POST_MEDIA_IS) d) AS only_in_python,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.BRIDGE_POST_MEDIA_IS EXCEPT SELECT * FROM Group_ID_21.BRIDGE_POST_MEDIA_python) d) AS only_in_IS
UNION ALL
SELECT 'BRIDGE_POST_HASHTAG' AS table_name,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.BRIDGE_POST_HASHTAG_python) AS rows_python,
       (SELECT COUNT_BIG(*) FROM Group_ID_21.BRIDGE_POST_HASHTAG_IS)     AS rows_IS,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.BRIDGE_POST_HASHTAG_python EXCEPT SELECT * FROM Group_ID_21.BRIDGE_POST_HASHTAG_IS) d) AS only_in_python,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM Group_ID_21.BRIDGE_POST_HASHTAG_IS EXCEPT SELECT * FROM Group_ID_21.BRIDGE_POST_HASHTAG_python) d) AS only_in_IS;
GO
