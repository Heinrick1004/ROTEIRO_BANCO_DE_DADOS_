/* Sessao B: tente atualizar o mesmo produto enquanto uma Sessao A aguarda. */
USE [LojaVirtual];
GO
SET NOCOUNT ON;
SET LOCK_TIMEOUT 15000;

DECLARE @ProdutoID int;
DECLARE @Inicio datetime2(3) = SYSUTCDATETIME();
DECLARE @LinhasAfetadas int;

SELECT @ProdutoID = ProdutoID
FROM dbo.Produtos
WHERE Nome = N'Luminária de Mesa';

BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.Produtos
    SET Estoque = Estoque + 1
    WHERE ProdutoID = @ProdutoID;
    SET @LinhasAfetadas = @@ROWCOUNT;

    ROLLBACK TRANSACTION;

    SELECT @LinhasAfetadas AS LinhasAfetadas,
           DATEDIFF(millisecond, @Inicio, SYSUTCDATETIME()) AS DuracaoMS,
           @@TRANCOUNT AS TransacoesAbertas;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
