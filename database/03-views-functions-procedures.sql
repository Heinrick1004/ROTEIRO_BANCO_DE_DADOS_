/*
    LojaVirtual | Roteiro 3: views, functions e stored procedures
    Execute depois dos Roteiros 0, 1 e 2.
*/
USE [LojaVirtual];
GO
SET NOCOUNT ON;
GO

/* 3.1 - Views. As definicoes nao usam ORDER BY. */
CREATE OR ALTER VIEW dbo.vw_ProdutosAtivos
AS
    SELECT p.ProdutoID,
           p.Nome AS Produto,
           c.Nome AS Categoria,
           p.Preco,
           p.Estoque
    FROM dbo.Produtos AS p
    INNER JOIN dbo.Categorias AS c
        ON c.CategoriaID = p.CategoriaID
    WHERE p.Ativo = 1;
GO

CREATE OR ALTER VIEW dbo.vw_ResumoPedidos
AS
    SELECT p.PedidoID,
           p.ClienteID,
           c.Nome AS Cliente,
           p.DataPedido,
           p.StatusPedido,
           COUNT(ip.ItemPedidoID) AS QuantidadeItens,
           COALESCE(SUM(ip.Quantidade), 0) AS QuantidadeUnidades,
           CONVERT(decimal(12,2), COALESCE(SUM(ip.Quantidade * ip.PrecoUnitario), 0)) AS ValorCalculado
    FROM dbo.Pedidos AS p
    INNER JOIN dbo.Clientes AS c
        ON c.ClienteID = p.ClienteID
    LEFT JOIN dbo.ItensPedido AS ip
        ON ip.PedidoID = p.PedidoID
    GROUP BY p.PedidoID, p.ClienteID, c.Nome, p.DataPedido, p.StatusPedido;
GO

CREATE OR ALTER VIEW dbo.vw_ClientesSemPedidos
AS
    SELECT c.ClienteID, c.Nome, c.Email, c.Cidade, c.Estado
    FROM dbo.Clientes AS c
    LEFT JOIN dbo.Pedidos AS p
        ON p.ClienteID = c.ClienteID
    WHERE p.PedidoID IS NULL;
GO

/* 3.2 - Funcoes: scalar para subtotal e inline table-valued por cliente. */
CREATE OR ALTER FUNCTION dbo.fn_CalcularSubtotal
(
    @Quantidade int,
    @PrecoUnitario decimal(10,2)
)
RETURNS decimal(19,2)
AS
BEGIN
    RETURN CONVERT(decimal(19,2), @Quantidade * @PrecoUnitario);
END;
GO

CREATE OR ALTER FUNCTION dbo.fn_PedidosPorCliente
(
    @ClienteID int
)
RETURNS TABLE
AS
RETURN
(
    SELECT p.PedidoID, p.ClienteID, p.DataPedido, p.StatusPedido, p.ValorTotal
    FROM dbo.Pedidos AS p
    WHERE p.ClienteID = @ClienteID
);
GO

/* 3.3 - Procedures para consulta filtrada e atualizacao de preco. */
CREATE OR ALTER PROCEDURE dbo.sp_ListarPedidosCliente
    @ClienteID int,
    @StatusPedido nvarchar(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @ClienteID IS NULL OR @ClienteID <= 0
        THROW 51030, 'Informe um ClienteID valido.', 1;

    IF NOT EXISTS (SELECT 1 FROM dbo.Clientes WHERE ClienteID = @ClienteID)
        THROW 51031, 'Cliente nao encontrado.', 1;

    SELECT PedidoID, ClienteID, Cliente, DataPedido, StatusPedido,
           QuantidadeItens, QuantidadeUnidades, ValorCalculado
    FROM dbo.vw_ResumoPedidos
    WHERE ClienteID = @ClienteID
      AND (@StatusPedido IS NULL OR StatusPedido = @StatusPedido)
    ORDER BY DataPedido DESC, PedidoID DESC;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_AtualizarPrecoProduto
    @ProdutoID int,
    @NovoPreco decimal(10,2),
    @LinhasAfetadas int OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET @LinhasAfetadas = 0;

    IF @ProdutoID IS NULL OR @ProdutoID <= 0
        THROW 51032, 'Informe um ProdutoID valido.', 1;

    IF @NovoPreco IS NULL OR @NovoPreco <= 0
        THROW 51033, 'O novo preco deve ser maior que zero.', 1;

    IF NOT EXISTS (SELECT 1 FROM dbo.Produtos WHERE ProdutoID = @ProdutoID)
        THROW 51034, 'Produto nao encontrado.', 1;

    UPDATE dbo.Produtos
    SET Preco = @NovoPreco
    WHERE ProdutoID = @ProdutoID;

    SET @LinhasAfetadas = @@ROWCOUNT;

    IF @LinhasAfetadas <> 1
        THROW 51035, 'A atualizacao nao afetou exatamente o produto informado.', 1;
END;
GO

/* 3.4 - Testes das views e das funcoes. */
DECLARE @ClienteComPedidoID int;
DECLARE @ClienteSemPedidoID int;
DECLARE @ClienteSemPedidoCriado bit = 0;
DECLARE @ProdutoTesteID int;
DECLARE @StatusPedidoTeste nvarchar(20);

SELECT @ClienteComPedidoID = ClienteID
FROM dbo.Clientes
WHERE Email = N'ana.souza@lojavirtual.local';

SELECT @ClienteSemPedidoID = ClienteID
FROM dbo.Clientes
WHERE Email = N'teste.r3.sem.pedidos@lojavirtual.local';

IF @ClienteSemPedidoID IS NULL
BEGIN
    INSERT INTO dbo.Clientes (Nome, Email, Cidade, Estado)
    VALUES (N'Cliente Teste R3', N'teste.r3.sem.pedidos@lojavirtual.local', N'Santos', 'SP');
    SET @ClienteSemPedidoID = CONVERT(int, SCOPE_IDENTITY());
    SET @ClienteSemPedidoCriado = 1;
END;

IF EXISTS (SELECT 1 FROM dbo.Pedidos WHERE ClienteID = @ClienteSemPedidoID)
    THROW 51048, 'Validacao R3: o cliente fixture precisa permanecer sem pedidos.', 1;

SELECT @ProdutoTesteID = ProdutoID
FROM dbo.Produtos
WHERE Nome = N'Mouse Wireless';

IF @ClienteComPedidoID IS NULL OR @ClienteSemPedidoID IS NULL OR @ProdutoTesteID IS NULL
    THROW 51042, 'Validacao R3: faltam registros de demonstracao necessarios aos testes.', 1;

SELECT TOP (1) @StatusPedidoTeste = StatusPedido
FROM dbo.Pedidos
WHERE ClienteID = @ClienteComPedidoID
ORDER BY DataPedido DESC, PedidoID DESC;

IF @StatusPedidoTeste IS NULL
    THROW 51049, 'Validacao R3: o cliente de teste precisa possuir ao menos um pedido.', 1;

PRINT 'Teste da funcao escalar: 3 x R$ 10,00';
SELECT dbo.fn_CalcularSubtotal(3, 10.00) AS SubtotalCalculado;

PRINT 'Subtotal de cada item calculado pela funcao escalar';
SELECT ip.ItemPedidoID, ip.PedidoID, pr.Nome AS Produto,
       ip.Quantidade, ip.PrecoUnitario,
       dbo.fn_CalcularSubtotal(ip.Quantidade, ip.PrecoUnitario) AS SubtotalCalculado
FROM dbo.ItensPedido AS ip
INNER JOIN dbo.Produtos AS pr
    ON pr.ProdutoID = ip.ProdutoID
ORDER BY ip.PedidoID, ip.ItemPedidoID;

PRINT 'Comparacao do total calculado pela funcao com vw_ResumoPedidos';
;WITH TotaisPelaFuncao AS
(
    SELECT p.PedidoID,
           CONVERT(decimal(12,2), COALESCE
           (
               SUM(dbo.fn_CalcularSubtotal(ip.Quantidade, ip.PrecoUnitario)),
               0
           )) AS ValorCalculadoPelaFuncao
    FROM dbo.Pedidos AS p
    LEFT JOIN dbo.ItensPedido AS ip
        ON ip.PedidoID = p.PedidoID
    GROUP BY p.PedidoID
)
SELECT v.PedidoID, v.Cliente, v.ValorCalculado,
       t.ValorCalculadoPelaFuncao
FROM dbo.vw_ResumoPedidos AS v
INNER JOIN TotaisPelaFuncao AS t
    ON t.PedidoID = v.PedidoID
ORDER BY v.PedidoID;

IF EXISTS
(
    SELECT 1
    FROM dbo.vw_ResumoPedidos AS v
    INNER JOIN
    (
        SELECT p.PedidoID,
               CONVERT(decimal(12,2), COALESCE
               (
                   SUM(dbo.fn_CalcularSubtotal(ip.Quantidade, ip.PrecoUnitario)),
                   0
               )) AS ValorCalculadoPelaFuncao
        FROM dbo.Pedidos AS p
        LEFT JOIN dbo.ItensPedido AS ip
            ON ip.PedidoID = p.PedidoID
        GROUP BY p.PedidoID
    ) AS t
        ON t.PedidoID = v.PedidoID
    WHERE v.ValorCalculado <> t.ValorCalculadoPelaFuncao
)
    THROW 51047, 'Teste R3 falhou: a funcao escalar difere do valor calculado pela view.', 1;

PRINT 'Teste da funcao de tabela para cliente com pedidos';
SELECT PedidoID, ClienteID, DataPedido, StatusPedido, ValorTotal
FROM dbo.fn_PedidosPorCliente(@ClienteComPedidoID)
ORDER BY DataPedido;

PRINT 'Teste da funcao de tabela para cliente sem pedidos';
SELECT PedidoID, ClienteID, DataPedido, StatusPedido, ValorTotal
FROM dbo.fn_PedidosPorCliente(@ClienteSemPedidoID);

PRINT 'Teste da funcao de tabela para identificador inexistente (resultado vazio)';
SELECT PedidoID, ClienteID, DataPedido, StatusPedido, ValorTotal
FROM dbo.fn_PedidosPorCliente(999999);

PRINT 'Teste de vw_ProdutosAtivos';
SELECT ProdutoID, Produto, Categoria, Preco, Estoque
FROM dbo.vw_ProdutosAtivos
ORDER BY Produto;

PRINT 'Teste de vw_ResumoPedidos';
SELECT PedidoID, ClienteID, Cliente, DataPedido, StatusPedido,
       QuantidadeItens, QuantidadeUnidades, ValorCalculado
FROM dbo.vw_ResumoPedidos
ORDER BY DataPedido;

PRINT 'Teste de vw_ClientesSemPedidos';
SELECT ClienteID, Nome, Email, Cidade, Estado
FROM dbo.vw_ClientesSemPedidos
ORDER BY Nome;

/* 3.5 - Testes da procedure de pedidos: status, NULL e cliente sem compras. */
PRINT CONCAT('Pedidos de Ana com status existente: ', @StatusPedidoTeste);
EXEC dbo.sp_ListarPedidosCliente @ClienteID = @ClienteComPedidoID, @StatusPedido = @StatusPedidoTeste;

PRINT 'Todos os pedidos de Ana (status NULL)';
EXEC dbo.sp_ListarPedidosCliente @ClienteID = @ClienteComPedidoID, @StatusPedido = NULL;

PRINT 'Cliente existente sem pedidos';
EXEC dbo.sp_ListarPedidosCliente @ClienteID = @ClienteSemPedidoID, @StatusPedido = NULL;

DECLARE @ErroTeste int;

SET @ErroTeste = NULL;
BEGIN TRY
    EXEC dbo.sp_ListarPedidosCliente @ClienteID = 999999, @StatusPedido = NULL;
END TRY
BEGIN CATCH
    SET @ErroTeste = ERROR_NUMBER();
END CATCH;
IF @ErroTeste IS NULL
    THROW 51036, 'Teste R3 falhou: ClienteID inexistente deveria ser rejeitado.', 1;
IF @ErroTeste <> 51031
    THROW 51043, 'Teste R3 falhou: a procedure retornou um erro inesperado para ClienteID inexistente.', 1;
PRINT CONCAT('Identificador inexistente rejeitado pela procedure; erro ', @ErroTeste, '.');

/* 3.6 - Testes da atualizacao de preco, incluindo parametros invalidos. */
DECLARE @LinhasAfetadas int;

EXEC dbo.sp_AtualizarPrecoProduto
    @ProdutoID = @ProdutoTesteID,
    @NovoPreco = 95.00,
    @LinhasAfetadas = @LinhasAfetadas OUTPUT;
SELECT @LinhasAfetadas AS LinhasAfetadas;
IF @LinhasAfetadas <> 1
    THROW 51044, 'Teste R3 falhou: a atualizacao valida deveria afetar uma linha.', 1;

PRINT 'Confirmacao da alteracao pela view';
SELECT ProdutoID, Produto, Categoria, Preco, Estoque
FROM dbo.vw_ProdutosAtivos
WHERE ProdutoID = @ProdutoTesteID;

SET @ErroTeste = NULL;
BEGIN TRY
    EXEC dbo.sp_AtualizarPrecoProduto
        @ProdutoID = @ProdutoTesteID,
        @NovoPreco = 0.00,
        @LinhasAfetadas = @LinhasAfetadas OUTPUT;
END TRY
BEGIN CATCH
    SET @ErroTeste = ERROR_NUMBER();
END CATCH;
IF @ErroTeste IS NULL
    THROW 51037, 'Teste R3 falhou: preco zero deveria ser rejeitado.', 1;
IF @ErroTeste <> 51033
    THROW 51045, 'Teste R3 falhou: a procedure retornou um erro inesperado para preco zero.', 1;
PRINT CONCAT('Preco invalido rejeitado pela procedure; erro ', @ErroTeste, '.');

SET @ErroTeste = NULL;
BEGIN TRY
    EXEC dbo.sp_AtualizarPrecoProduto
        @ProdutoID = 2147483647,
        @NovoPreco = 100.00,
        @LinhasAfetadas = @LinhasAfetadas OUTPUT;
END TRY
BEGIN CATCH
    SET @ErroTeste = ERROR_NUMBER();
END CATCH;
IF @ErroTeste IS NULL
    THROW 51038, 'Teste R3 falhou: ProdutoID inexistente deveria ser rejeitado.', 1;
IF @ErroTeste <> 51034
    THROW 51046, 'Teste R3 falhou: a procedure retornou um erro inesperado para ProdutoID inexistente.', 1;
PRINT CONCAT('Produto inexistente rejeitado pela procedure; erro ', @ErroTeste, '.');

PRINT 'Resumo conceitual: views encapsulam consultas sem parametros; functions retornam um valor ou tabela e podem ser compostas em consultas; procedures executam uma rotina, aceitam parametros e podem alterar dados ou retornar conjuntos e parametros OUTPUT.';

IF @ClienteSemPedidoCriado = 1
BEGIN
    DELETE FROM dbo.Clientes
    WHERE ClienteID = @ClienteSemPedidoID
      AND Email = N'teste.r3.sem.pedidos@lojavirtual.local'
      AND NOT EXISTS
      (
          SELECT 1 FROM dbo.Pedidos WHERE ClienteID = @ClienteSemPedidoID
      );

    IF @@ROWCOUNT <> 1
        THROW 51070, 'Validacao R3: a linha fixture sem pedidos nao foi removida com seguranca.', 1;
END;

/* 3.7 - Confirmacao dos objetos criados. */
IF (SELECT COUNT(*) FROM sys.views WHERE name IN
    (N'vw_ProdutosAtivos', N'vw_ResumoPedidos', N'vw_ClientesSemPedidos')) <> 3
    THROW 51039, 'Validacao R3: uma ou mais views nao foram encontradas.', 1;
IF (SELECT COUNT(*) FROM sys.objects WHERE name IN
    (N'fn_CalcularSubtotal', N'fn_PedidosPorCliente') AND type IN ('FN', 'IF')) <> 2
    THROW 51040, 'Validacao R3: uma ou mais funcoes nao foram encontradas.', 1;
IF (SELECT COUNT(*) FROM sys.procedures WHERE name IN
    (N'sp_ListarPedidosCliente', N'sp_AtualizarPrecoProduto')) <> 2
    THROW 51041, 'Validacao R3: uma ou mais procedures nao foram encontradas.', 1;

PRINT 'Roteiro 3 executado e objetos confirmados.';
GO
