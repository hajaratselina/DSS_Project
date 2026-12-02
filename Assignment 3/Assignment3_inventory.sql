-- Assignment 3 · inventory of Group_ID_21_DB (read-only)
-- Expected with schema v6 (since 29 Nov): 16 tables in Group_ID_21 (8 _python, 8 _IS),
-- 26 foreign keys and 4 check constraints (section 2 lists the tables; section 3 the foreign keys),
-- plus the SSMS diagram objects in dbo (sysdiagrams, fn_diagramobjects, sp_*diagram*).
USE Group_ID_21_DB;
GO

-- 1. Every object we created, by schema
SELECT s.name AS schema_name, o.name AS object_name, o.type_desc,
       OBJECT_NAME(o.parent_object_id) AS belongs_to, o.create_date, o.modify_date
FROM sys.objects o
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE o.is_ms_shipped = 0
  AND o.type IN ('U','V','P','FN','IF','TF','TR','SQ')
ORDER BY s.name, o.type_desc, o.name;

-- 2. Tables: rows, columns, size
SELECT s.name AS schema_name, t.name AS table_name,
       SUM(CASE WHEN p.index_id IN (0,1) THEN p.rows ELSE 0 END) AS row_count,
       (SELECT COUNT(*) FROM sys.columns c WHERE c.object_id = t.object_id) AS columns,
       CAST(SUM(a.total_pages) * 8 / 1024.0 AS DECIMAL(10,2)) AS size_mb
FROM sys.tables t
JOIN sys.schemas s          ON s.schema_id = t.schema_id
JOIN sys.partitions p       ON p.object_id = t.object_id
JOIN sys.allocation_units a ON a.container_id = p.partition_id
GROUP BY s.name, t.name, t.object_id
ORDER BY s.name, t.name;

-- 3. Foreign keys
SELECT OBJECT_SCHEMA_NAME(fk.parent_object_id) AS from_schema,
       OBJECT_NAME(fk.parent_object_id)        AS from_table,
       COL_NAME(fkc.parent_object_id, fkc.parent_column_id) AS from_column,
       OBJECT_SCHEMA_NAME(fk.referenced_object_id) AS to_schema,
       OBJECT_NAME(fk.referenced_object_id)    AS to_table
FROM sys.foreign_keys fk
JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id = fk.object_id
ORDER BY from_table, from_column;
GO
