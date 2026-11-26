/*
    LojaVirtual | Roteiro 2: consultas e analises
    Execute depois dos Roteiros 0 e 1.
    Acrescenta um cliente sem pedidos para cobrir as consultas LEFT JOIN.
*/
USE [LojaVirtual];
GO
SET NOCOUNT ON;

/* Dados complementares necessarios para a analise de clientes sem compras. */
IF NOT EXISTS
(
    SELECT 1
    FROM dbo.Clientes
    WHERE Email = N'diego.alves@lojavirtual.local'
)
BEGIN
    INSERT INTO dbo.Clientes (Nome, Email, Cidade, Estado)
    VALUES (N'Diego Alves', N'diego.alves@lojavirtual.local', N'Santos', 'SP');
END;

/* 2.1 - Filtros, ordenacao e operadores logicos */
PRINT '1. Clientes do estado de SP em ordem alfabetica';
SELECT ClienteID, Nome, Email, Cidade, Estado
FROM dbo.Clientes
WHERE Estado = 'SP'
ORDER BY Nome;

PRINT '2. Busca de clientes por parte do nome';
SELECT ClienteID, Nome, Email
FROM dbo.Clientes
WHERE Nome LIKE N'%Sou%'
ORDER BY Nome;

PRINT '3. Produtos ativos em uma faixa de preco';
SELECT ProdutoID, Nome, Preco, Estoque
FROM dbo.Produtos
WHERE Ativo = 1
  AND Preco BETWEEN 50.00 AND 500.00
ORDER BY Preco, Nome;

PRINT '4. Produtos com estoque inferior a dez unidades';
SELECT ProdutoID, Nome, Estoque
FROM dbo.Produtos
WHERE Estoque < 10
ORDER BY Estoque, Nome;

PRINT '5. Status distintos dos pedidos';
SELECT DISTINCT StatusPedido
FROM dbo.Pedidos
ORDER BY StatusPedido;

PRINT 'Consulta com AND, OR, IN e NOT';
SELECT PedidoID, ClienteID, StatusPedido, DataPedido, ValorTotal
FROM dbo.Pedidos
WHERE (StatusPedido = N'Pendente' OR StatusPedido = N'Pago')
  AND StatusPedido IN (N'Pendente', N'Pago')
  AND NOT (ValorTotal < 0)
ORDER BY DataPedido;

/* 2.2 - Relacionamentos */
PRINT '6. Produtos e categorias';
SELECT p.ProdutoID, p.Nome AS Produto, c.Nome AS Categoria,
       p.Preco, p.Estoque, p.Ativo
FROM dbo.Produtos AS p
INNER JOIN dbo.Categorias AS c
    ON c.CategoriaID = p.CategoriaID
ORDER BY c.Nome, p.Nome;

PRINT '7. Pedidos com nome e email do cliente';
SELECT p.PedidoID, c.Nome AS Cliente, c.Email, p.DataPedido,
       p.StatusPedido, p.ValorTotal
FROM dbo.Pedidos AS p
INNER JOIN dbo.Clientes AS c
    ON c.ClienteID = p.ClienteID
ORDER BY p.DataPedido;

PRINT '8. Itens com produto, quantidade, preco e subtotal';
SELECT ip.PedidoID, pr.Nome AS Produto, ip.Quantidade,
       ip.PrecoUnitario,
       CONVERT(decimal(12,2), ip.Quantidade * ip.PrecoUnitario) AS Subtotal
FROM dbo.ItensPedido AS ip
INNER JOIN dbo.Produtos AS pr
    ON pr.ProdutoID = ip.ProdutoID
ORDER BY ip.PedidoID, pr.Nome;

PRINT '9. Todos os clientes, inclusive sem pedidos (LEFT JOIN)';
SELECT c.ClienteID, c.Nome AS Cliente, p.PedidoID,
       p.DataPedido, p.StatusPedido, p.ValorTotal
FROM dbo.Clientes AS c
LEFT JOIN dbo.Pedidos AS p
    ON p.ClienteID = c.ClienteID
ORDER BY c.Nome, p.DataPedido;

/* 2.3 - Agregacoes */
PRINT '10. Quantidade total de clientes, produtos e pedidos';
SELECT
    (SELECT COUNT_BIG(*) FROM dbo.Clientes) AS TotalClientes,
    (SELECT COUNT_BIG(*) FROM dbo.Produtos) AS TotalProdutos,
    (SELECT COUNT_BIG(*) FROM dbo.Pedidos) AS TotalPedidos;

PRINT '11. Menor, maior e media dos precos ativos';
SELECT MIN(Preco) AS MenorPreco,
       MAX(Preco) AS MaiorPreco,
       CONVERT(decimal(10,2), AVG(Preco)) AS PrecoMedio
FROM dbo.Produtos
WHERE Ativo = 1;

PRINT '12. Quantidade de produtos e preco medio por categoria';
SELECT c.CategoriaID, c.Nome AS Categoria,
       COUNT(p.ProdutoID) AS QuantidadeProdutos,
       CONVERT(decimal(10,2), AVG(p.Preco)) AS PrecoMedio
FROM dbo.Categorias AS c
LEFT JOIN dbo.Produtos AS p
    ON p.CategoriaID = c.CategoriaID
GROUP BY c.CategoriaID, c.Nome
ORDER BY c.Nome;

PRINT '13. Valor vendido e quantidade de pedidos por cliente';
SELECT c.ClienteID, c.Nome AS Cliente,
       COUNT(p.PedidoID) AS QuantidadePedidos,
       CONVERT(decimal(12,2), COALESCE(SUM(p.ValorTotal), 0)) AS TotalComprado
FROM dbo.Clientes AS c
LEFT JOIN dbo.Pedidos AS p
    ON p.ClienteID = c.ClienteID
GROUP BY c.ClienteID, c.Nome
ORDER BY TotalComprado DESC, c.Nome;

PRINT '14. Categorias com mais de um produto';
SELECT c.CategoriaID, c.Nome AS Categoria,
       COUNT(p.ProdutoID) AS QuantidadeProdutos
FROM dbo.Categorias AS c
INNER JOIN dbo.Produtos AS p
    ON p.CategoriaID = c.CategoriaID
GROUP BY c.CategoriaID, c.Nome
HAVING COUNT(p.ProdutoID) > 1
ORDER BY QuantidadeProdutos DESC, c.Nome;

/* 2.4 - Subconsultas e classificacao */
PRINT '15. Produtos com preco acima da media geral';
SELECT ProdutoID, Nome, Preco
FROM dbo.Produtos
WHERE Preco > (SELECT AVG(Preco) FROM dbo.Produtos)
ORDER BY Preco DESC;

PRINT '16. Clientes que ja realizaram pedidos';
SELECT c.ClienteID, c.Nome, c.Email
FROM dbo.Clientes AS c
WHERE EXISTS
(
    SELECT 1
    FROM dbo.Pedidos AS p
    WHERE p.ClienteID = c.ClienteID
)
ORDER BY c.Nome;

PRINT '17. Pedido(s) de maior valor';
SELECT p.PedidoID, c.Nome AS Cliente, p.DataPedido, p.ValorTotal
FROM dbo.Pedidos AS p
INNER JOIN dbo.Clientes AS c
    ON c.ClienteID = p.ClienteID
WHERE p.ValorTotal = (SELECT MAX(ValorTotal) FROM dbo.Pedidos)
ORDER BY p.PedidoID;

PRINT '18. Classificacao de estoque';
SELECT ProdutoID, Nome, Estoque,
       CASE
           WHEN Estoque = 0 THEN N'Crítico'
           WHEN Estoque < 10 THEN N'Baixo'
           ELSE N'Adequado'
       END AS ClassificacaoEstoque
FROM dbo.Produtos
WHERE Ativo = 1
ORDER BY Estoque, Nome;

/* 2.5 - Sintese gerencial incluindo clientes sem compras */
PRINT 'Sintese gerencial: pedidos, total comprado e media por cliente';
SELECT c.ClienteID, c.Nome AS Cliente,
       COUNT(p.PedidoID) AS QuantidadePedidos,
       CONVERT(decimal(12,2), COALESCE(SUM(p.ValorTotal), 0)) AS TotalComprado,
       CONVERT(decimal(12,2), AVG(p.ValorTotal)) AS ValorMedioPedidos
FROM dbo.Clientes AS c
LEFT JOIN dbo.Pedidos AS p
    ON p.ClienteID = c.ClienteID
GROUP BY c.ClienteID, c.Nome
ORDER BY COALESCE(SUM(p.ValorTotal), 0) DESC, c.Nome;

PRINT 'Maior valor acumulado por cliente';
;WITH TotaisCliente AS
(
    SELECT c.ClienteID, c.Nome,
           COALESCE(SUM(p.ValorTotal), 0) AS TotalComprado
    FROM dbo.Clientes AS c
    LEFT JOIN dbo.Pedidos AS p
        ON p.ClienteID = c.ClienteID
    GROUP BY c.ClienteID, c.Nome
)
SELECT ClienteID, Nome, TotalComprado
FROM TotaisCliente
WHERE TotalComprado = (SELECT MAX(TotalComprado) FROM TotaisCliente);

PRINT 'Produtos que precisam de reposicao (estoque abaixo de dez)';
SELECT ProdutoID, Nome, Estoque
FROM dbo.Produtos
WHERE Ativo = 1
  AND Estoque < 10
ORDER BY Estoque, Nome;

PRINT 'Categoria(s) com maior quantidade de produtos';
;WITH QuantidadePorCategoria AS
(
    SELECT c.CategoriaID, c.Nome,
           COUNT(p.ProdutoID) AS QuantidadeProdutos
    FROM dbo.Categorias AS c
    LEFT JOIN dbo.Produtos AS p
        ON p.CategoriaID = c.CategoriaID
    GROUP BY c.CategoriaID, c.Nome
)
SELECT CategoriaID, Nome, QuantidadeProdutos
FROM QuantidadePorCategoria
WHERE QuantidadeProdutos =
(
    SELECT MAX(QuantidadeProdutos)
    FROM QuantidadePorCategoria
);

PRINT 'Clientes sem pedidos (IS NULL)';
SELECT c.ClienteID, c.Nome, c.Email
FROM dbo.Clientes AS c
LEFT JOIN dbo.Pedidos AS p
    ON p.ClienteID = c.ClienteID
WHERE p.PedidoID IS NULL
ORDER BY c.Nome;

/* 2.6 - Validacao da amostra complementar */
IF NOT EXISTS
(
    SELECT 1
    FROM dbo.Clientes AS c
    LEFT JOIN dbo.Pedidos AS p
        ON p.ClienteID = c.ClienteID
    WHERE c.Email = N'diego.alves@lojavirtual.local'
      AND p.PedidoID IS NULL
)
    THROW 51020, 'Validacao R2: o cliente complementar sem pedidos nao foi encontrado.', 1;

PRINT 'Roteiro 2 executado; o cliente sem pedidos esta disponivel para as analises.';
GO
