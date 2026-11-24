-- =====================================================================
-- Assignment 7 · where to restart the chunked fact load (read-only)
-- The chunks cut the server's truth_id into ranges of ChunkSize (120,000).
-- restart_from = the start of the chunk holding the last loaded post:
-- set the SSIS variable StartFrom to it and run the package again
-- (that chunk is deleted and reloaded; earlier chunks stay).
-- =====================================================================
USE Group_ID_21_DB;
GO
DECLARE @ChunkSize int = 120000;
SELECT COUNT_BIG(*)                               AS events_loaded,
       MAX(e.truth_id)                            AS last_truth_id_loaded,
       (MAX(e.truth_id) / @ChunkSize) * @ChunkSize AS restart_from
FROM Group_ID_21.FACT_EVENTS_IS f
JOIN ProjectAdditionalData2627.dbo.events e ON e.event_id = f.event_id;
GO
