/*
    LojaVirtual | Preparacao de um pedido novo para repetir a corrida do R5.
    Nao altera pagamentos, pedidos ou itens anteriores; apenas cria um pedido
    de teste identificavel para Diego Alves em 01/06/2026.
*/
USE [LojaVirtual];
GO
SET NOCOUNT ON;

DECLARE @ClienteID int;
DECLARE @ProdutoID int;
DECLARE @Preco decimal(10,2);
DECLARE @EstoqueAntes int;
DECLARE @PedidoID int;
DECLARE @DataPedido datetime2(0) = CONVERT(datetime2(0), '2026-06-01T10:00:00', 126);

SELECT @ClienteID = ClienteID
FROM dbo.Clientes
WHERE Email = N'diego.alves@lojavirtual.local';

SELECT @ProdutoID = ProdutoID, @Preco = Preco, @EstoqueAntes = Estoque
FROM dbo.Produtos
WHERE Nome = N'Luminária de Mesa';

IF @ClienteID IS NULL OR @ProdutoID IS NULL OR @EstoqueAntes < 1
    THROW 51150, 'Preparacao R5: cliente, produto ou unidade de estoque indisponivel.', 1;

IF NOT EXISTS
(
    SELECT 1 FROM dbo.Pedidos
    WHERE ClienteID = @ClienteID AND DataPedido = @DataPedido
)
BEGIN
    INSERT INTO dbo.Pedidos (ClienteID, DataPedido, StatusPedido, ValorTotal)
    VALUES (@ClienteID, @DataPedido, N'Pendente', @Preco);
END;

SELECT @PedidoID = PedidoID
FROM dbo.Pedidos
WHERE ClienteID = @ClienteID AND DataPedido = @DataPedido;

IF NOT EXISTS
(
    SELECT 1 FROM dbo.ItensPedido
    WHERE PedidoID = @PedidoID AND ProdutoID = @ProdutoID
)
BEGIN
    INSERT INTO dbo.ItensPedido (PedidoID, ProdutoID, Quantidade, PrecoUnitario)
    VALUES (@PedidoID, @ProdutoID, 1, @Preco);
END;

IF (SELECT StatusPedido FROM dbo.Pedidos WHERE PedidoID = @PedidoID) <> N'Pendente'
   OR EXISTS (SELECT 1 FROM dbo.Pagamentos WHERE PedidoID = @PedidoID)
    THROW 51151, 'Preparacao R5: o pedido da auditoria ja foi processado; escolha nova data de teste.', 1;

IF (SELECT COUNT(*) FROM dbo.ItensPedido WHERE PedidoID = @PedidoID) <> 1
   OR (SELECT SUM(Quantidade) FROM dbo.ItensPedido WHERE PedidoID = @PedidoID) <> 1
   OR (SELECT ValorTotal FROM dbo.Pedidos WHERE PedidoID = @PedidoID) <> @Preco
    THROW 51152, 'Preparacao R5: pedido de teste nao corresponde a uma unidade da luminaria.', 1;

SELECT @PedidoID AS PedidoIDConcorrente,
       @DataPedido AS DataPedido,
       N'Pendente' AS StatusInicial,
       @Preco AS ValorPedido,
       @EstoqueAntes AS EstoqueAntesDoTeste,
       1 AS QuantidadeSolicitada;
GO
