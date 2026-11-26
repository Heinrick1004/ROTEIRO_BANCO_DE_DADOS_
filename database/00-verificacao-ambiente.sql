/*
    LojaVirtual | Roteiro 0: verificacao do ambiente
    Execute conectado a instancia do SQL Server antes dos demais roteiros.
    Este arquivo somente consulta informacoes do servidor.
*/
SET NOCOUNT ON;

DECLARE @VersaoPrincipal int =
    TRY_CONVERT(int, SERVERPROPERTY('ProductMajorVersion'));

SELECT
    CAST(SERVERPROPERTY('ProductVersion') AS varchar(32)) AS Versao,
    CAST(SERVERPROPERTY('ProductMajorVersion') AS varchar(8)) AS VersaoPrincipal,
    CAST(SERVERPROPERTY('Edition') AS varchar(128)) AS Edicao,
    CAST(SERVERPROPERTY('EngineEdition') AS int) AS TipoMecanismo,
    DB_NAME() AS BancoAtual;

IF @VersaoPrincipal IS NULL
    THROW 51000, 'Nao foi possivel identificar a versao do SQL Server.', 1;

IF @VersaoPrincipal < 16
    THROW 51001, 'Este projeto requer SQL Server 2022 (versao principal 16) ou compativel mais recente.', 1;

PRINT 'Ambiente compativel com SQL Server 2022 ou versao posterior.';
GO
