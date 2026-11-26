/* Sessao A: leitura em SERIALIZABLE; execute junto com 05-lock-session-b.sql. */
USE [LojaVirtual];
GO
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;

DECLARE @ProdutoID int;
DECLARE @Estoque int;
DECLARE @Inicio datetime2(3) = SYSUTCDATETIME();

SELECT @ProdutoID = ProdutoID
FROM dbo.Produtos
WHERE Nome = N'Luminária de Mesa';

BEGIN TRY
    BEGIN TRANSACTION;
    SELECT @Estoque = Estoque
    FROM dbo.Produtos
    WHERE ProdutoID = @ProdutoID;

    WAITFOR DELAY '00:00:06';
    COMMIT TRANSACTION;

    SELECT N'SERIALIZABLE' AS NivelIsolamento,
           @Estoque AS EstoqueLido,
           DATEDIFF(millisecond, @Inicio, SYSUTCDATETIME()) AS DuracaoMS,
           @@TRANCOUNT AS TransacoesAbertas;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
