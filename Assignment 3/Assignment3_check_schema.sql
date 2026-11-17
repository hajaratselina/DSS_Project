-- Assignment 3 · step 1: where can we create tables, and where did the first script put them?
-- Run in SSMS (connected to the course server over the Unipi VPN). Read-only: changes nothing.

USE Group_ID_21_DB;
GO

-- 1. Who am I, and which schema do new tables go to when no schema is named?
SELECT USER_NAME() AS db_user, SCHEMA_NAME() AS default_schema;

-- 2. Can I create tables in dbo and in Group_ID_21? (1 = yes, 0 = no)
SELECT
    HAS_PERMS_BY_NAME(DB_NAME(), 'DATABASE', 'CREATE TABLE')  AS can_create_table,
    HAS_PERMS_BY_NAME('dbo',         'SCHEMA', 'ALTER')       AS can_alter_dbo,
    HAS_PERMS_BY_NAME('Group_ID_21', 'SCHEMA', 'ALTER')       AS can_alter_group_schema;

-- 3. Every table in the database, with its schema and row count
SELECT s.name AS schema_name, t.name AS table_name, t.create_date,
       SUM(p.rows) AS row_count
FROM sys.tables t
JOIN sys.schemas s    ON s.schema_id = t.schema_id
JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0, 1)
GROUP BY s.name, t.name, t.create_date
ORDER BY s.name, t.name;

-- 4. The server's full events table (needed for Assignment 7): its columns and 5 rows
SELECT TABLE_SCHEMA, TABLE_NAME, COLUMN_NAME, DATA_TYPE, CHARACTER_MAXIMUM_LENGTH
FROM ProjectAdditionalData2627.INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'events'
ORDER BY ORDINAL_POSITION;

SELECT TOP 5 * FROM ProjectAdditionalData2627.dbo.events;
SELECT COUNT_BIG(*) AS events_rows FROM ProjectAdditionalData2627.dbo.events;
GO
