-- Assignment 3 · step 1: where can we create tables, and where did the first script put them?
-- Run in SSMS (connected to the course server over the Unipi VPN). Read-only: changes nothing.
-- Sections 1-4 were the first check (Nov 2026); section 5 checks the tables after
-- Assignment3_DataWarehouse_v6.sql (DECISION_LOG.md, 28 Nov 2026).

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

-- 5. Schema v6: 8 tables per copy in Group_ID_21, none in dbo
--    Expected: 16 rows, each copy with DIM_CATEGORY, DIM_DATE, DIM_EVENT_TYPE, DIM_FLAGS,
--    DIM_POST, DIM_TIME, DIM_USER and FACT_EVENTS; columns as below.
SELECT s.name AS schema_name, t.name AS table_name,
       (SELECT COUNT(*) FROM sys.columns c WHERE c.object_id = t.object_id) AS columns
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id = t.schema_id
WHERE t.name LIKE 'DIM[_]%' OR t.name LIKE 'FACT[_]%' OR t.name LIKE 'BRIDGE[_]%'
ORDER BY s.name, t.name;
-- columns: DIM_CATEGORY 6 · DIM_DATE 14 · DIM_EVENT_TYPE 4 · DIM_FLAGS 9 · DIM_POST 27 · DIM_TIME 5 · DIM_USER 10 · FACT_EVENTS 21

-- Foreign keys and check constraints per table (expected in total: 26 and 4)
SELECT OBJECT_NAME(k.parent_object_id) AS table_name,
       SUM(CASE WHEN k.type = 'F' THEN 1 ELSE 0 END) AS foreign_keys,
       SUM(CASE WHEN k.type = 'C' THEN 1 ELSE 0 END) AS check_constraints
FROM sys.objects k
WHERE k.type IN ('F', 'C') AND k.schema_id = SCHEMA_ID('Group_ID_21')
GROUP BY OBJECT_NAME(k.parent_object_id)
ORDER BY table_name;
-- per copy: DIM_POST 5 FKs · FACT_EVENTS 8 FKs and 1 check · DIM_FLAGS 1 check
GO
