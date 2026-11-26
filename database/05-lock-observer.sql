/* Observe somente requisicoes que aguardam bloqueios na base LojaVirtual. */
SELECT session_id, status, command, wait_type,
       blocking_session_id, wait_time
FROM sys.dm_exec_requests
WHERE database_id = DB_ID(N'LojaVirtual')
  AND wait_type LIKE N'LCK_M_%'
  AND blocking_session_id > 0
ORDER BY session_id;
GO
