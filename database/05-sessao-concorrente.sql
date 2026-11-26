/*
    LojaVirtual | Roteiro 5: bloco para duas sessoes concorrentes
    Execute este mesmo arquivo simultaneamente em duas janelas/conexoes.
    O roteiro 05 principal prepara o pedido de 02/05/2026.
*/
USE [LojaVirtual];
GO
SET NOCOUNT ON;

DECLARE @PedidoID int;

SELECT @PedidoID = p.PedidoID
FROM dbo.Pedidos AS p
INNER JOIN dbo.Clientes AS c
    ON c.ClienteID = p.ClienteID
WHERE c.Email = N'diego.alves@lojavirtual.local'
  AND p.DataPedido = CONVERT(datetime2(0), '2026-05-02T10:00:00', 126);

IF @PedidoID IS NULL
    THROW 51110, 'Pedido concorrente nao encontrado. Execute primeiro o Roteiro 5 principal.', 1;

BEGIN TRY
    EXEC dbo.sp_ProcessarPagamento
        @PedidoID = @PedidoID,
        @FormaPagamento = N'PIX';
    PRINT 'Pagamento concluido nesta conexao.';
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS ErroConcorrente,
           ERROR_MESSAGE() AS Mensagem;
END CATCH;

SELECT @@TRANCOUNT AS TransacoesAbertas;
GO
