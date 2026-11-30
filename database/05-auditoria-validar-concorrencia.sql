/* Validacao somente de leitura do pedido criado pelo teste concorrente R5. */
USE [LojaVirtual];
GO
SET NOCOUNT ON;

DECLARE @ClienteID int;
DECLARE @PedidoID int;
DECLARE @DataPedido datetime2(0) = CONVERT(datetime2(0), '2026-06-01T10:00:00', 126);
DECLARE @ProdutoID int;
DECLARE @Pagamentos int;
DECLARE @Quantidade int;
DECLARE @StatusPedido nvarchar(20);
DECLARE @TransacoesAbertas int;
DECLARE @EstadoTransacao int;

SELECT @ClienteID = ClienteID
FROM dbo.Clientes
WHERE Email = N'diego.alves@lojavirtual.local';

SELECT @PedidoID = PedidoID
FROM dbo.Pedidos
WHERE ClienteID = @ClienteID AND DataPedido = @DataPedido;

SELECT @ProdutoID = ProdutoID
FROM dbo.Produtos
WHERE Nome = N'Luminária de Mesa';

SELECT @Pagamentos = COUNT(*)
FROM dbo.Pagamentos
WHERE PedidoID = @PedidoID;

SELECT @Quantidade = COALESCE(SUM(Quantidade), 0)
FROM dbo.ItensPedido
WHERE PedidoID = @PedidoID AND ProdutoID = @ProdutoID;

SELECT @StatusPedido = StatusPedido
FROM dbo.Pedidos
WHERE PedidoID = @PedidoID;

SET @TransacoesAbertas = @@TRANCOUNT;
SET @EstadoTransacao = XACT_STATE();

SELECT p.PedidoID, p.StatusPedido, p.ValorTotal,
       @Pagamentos AS QuantidadePagamentos,
       @Quantidade AS UnidadesVendidas,
       pr.Estoque AS EstoqueDepoisDoTeste,
       pg.ValorPago
FROM dbo.Pedidos AS p
INNER JOIN dbo.Produtos AS pr ON pr.ProdutoID = @ProdutoID
LEFT JOIN dbo.Pagamentos AS pg ON pg.PedidoID = p.PedidoID
WHERE p.PedidoID = @PedidoID;

/* Consulte o estado fora do SELECT sobre tabelas para evitar o contexto da leitura. */
SELECT @TransacoesAbertas AS TransacoesAbertas,
       @EstadoTransacao AS EstadoTransacao;

IF @PedidoID IS NULL
   OR COALESCE(@StatusPedido, N'') <> N'Pago'
   OR @Pagamentos <> 1
   OR @Quantidade <> 1
   OR @TransacoesAbertas <> 0
   OR @EstadoTransacao <> 0
    THROW 51154, 'Validacao concorrente R5 falhou: status, pagamento, estoque ou transacao incorretos.', 1;
GO
