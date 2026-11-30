/*
    LojaVirtual | Roteiro 8: observa uma unica sessao SQLCMD identificada.
    Execute com -v SessaoAlvo=<ID retornado por 08-sessao-observada.sql>.
    Exige a permissao de monitoramento concedida pelo responsavel do ambiente.
    Nao seleciona login, host, texto SQL ou sessoes nao especificadas.
*/
USE [LojaVirtual];
GO
SET NOCOUNT ON;

DECLARE @SessaoAlvo int = TRY_CONVERT(int, N'$(SessaoAlvo)');

IF @SessaoAlvo IS NULL OR @SessaoAlvo <= 0 OR @SessaoAlvo = @@SPID
    THROW 51146, 'Informe o ID positivo de outra sessao de teste.', 1;

SELECT r.session_id,
       DB_NAME(r.database_id) AS Banco,
       r.status,
       r.command,
       r.cpu_time,
       r.total_elapsed_time,
       r.wait_type
FROM sys.dm_exec_requests AS r
INNER JOIN sys.dm_exec_sessions AS s
    ON s.session_id = r.session_id
WHERE r.session_id = @SessaoAlvo
  AND r.database_id = DB_ID()
  AND s.is_user_process = 1;
GO
