/*
    LojaVirtual | Sessao A/B da nova corrida de auditoria do R5.
    Execute o mesmo arquivo ao mesmo tempo em duas conexoes SQLCMD.
    As tres segundos iniciais permitem que ambas as conexoes se preparem.
*/
USE [LojaVirtual];
GO
SET NOCOUNT ON;

DECLARE @ClienteID int;
DECLARE @PedidoID int;
DECLARE @DataPedido datetime2(0) = CONVERT(datetime2(0), '2026-06-01T10:00:00', 126);

SELECT @ClienteID = ClienteID
FROM dbo.Clientes
WHERE Email = N'diego.alves@lojavirtual.local';

SELECT @PedidoID = PedidoID
FROM dbo.Pedidos
WHERE ClienteID = @ClienteID AND DataPedido = @DataPedido;

IF @PedidoID IS NULL
    THROW 51153, 'Corrida R5: execute primeiro 05-auditoria-preparar-concorrencia.sql.', 1;

WAITFOR DELAY '00:00:03';

BEGIN TRY
    EXEC dbo.sp_ProcessarPagamento
        @PedidoID = @PedidoID,
        @FormaPagamento = N'PIX';
    SELECT @PedidoID AS PedidoID, N'Pagamento concluido nesta conexao.' AS Resultado;
END TRY
BEGIN CATCH
    SELECT @PedidoID AS PedidoID,
           ERROR_NUMBER() AS ErroConcorrente,
           ERROR_MESSAGE() AS Resultado;
END CATCH;

SELECT @@TRANCOUNT AS TransacoesAbertas,
       XACT_STATE() AS EstadoTransacao;
GO
