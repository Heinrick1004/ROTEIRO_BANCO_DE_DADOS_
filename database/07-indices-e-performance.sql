/*
    LojaVirtual | Roteiro 7: indices e desempenho
    Execute depois dos Roteiros 0 a 6.
    STATISTICS PROFILE fornece plano e linhas reais no SQLCMD.
*/
USE [LojaVirtual];
GO
SET NOCOUNT ON;
GO

/* 7.1 - Diagnostico inicial dos indices e da consulta por cliente/período. */
PRINT 'Indices existentes em dbo.Pedidos antes da criacao do indice do roteiro';
SELECT i.name AS NomeIndice,
       i.type_desc AS TipoIndice,
       i.is_unique AS Unico,
       i.is_primary_key AS ChavePrimaria
FROM sys.indexes AS i
WHERE i.object_id = OBJECT_ID(N'dbo.Pedidos')
  AND i.index_id > 0
ORDER BY i.index_id;

DECLARE @ClienteID int;
DECLARE @Ano int = 2026;
DECLARE @DataInicial date = DATEFROMPARTS(@Ano, 1, 1);
DECLARE @DataFinal date = DATEFROMPARTS(@Ano + 1, 1, 1);
DECLARE @IndiceExistiaNoInicio bit = CASE
    WHEN EXISTS
    (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID(N'dbo.Pedidos')
          AND name = N'IX_Pedidos_Cliente_Data'
    ) THEN 1 ELSE 0 END;

SELECT @ClienteID = ClienteID
FROM dbo.Clientes
WHERE Email = N'ana.souza@lojavirtual.local';

IF @ClienteID IS NULL
    THROW 51130, 'Validacao R7: cliente de teste nao encontrado.', 1;

SET STATISTICS IO ON;
SET STATISTICS TIME ON;

IF @IndiceExistiaNoInicio = 0
BEGIN
    PRINT 'Consulta de pedidos por cliente e periodo antes do indice';
    SET STATISTICS PROFILE ON;
    SELECT p.PedidoID, p.DataPedido, p.StatusPedido, p.ValorTotal
    FROM dbo.Pedidos AS p
    WHERE p.ClienteID = @ClienteID
      AND p.DataPedido >= @DataInicial
      AND p.DataPedido < @DataFinal
    ORDER BY p.DataPedido;
    SET STATISTICS PROFILE OFF;
END;
ELSE
    PRINT 'Indice ja existia ao iniciar: a linha de base sem indice nao foi repetida; consulte a evidencia da primeira execucao.';

/* 7.2 - YEAR(DataPedido) e intervalo devem retornar as mesmas linhas. */
PRINT 'Consulta A medida diretamente: YEAR(DataPedido)';
SET STATISTICS PROFILE ON;
SELECT p.PedidoID, p.ClienteID, p.DataPedido, p.StatusPedido, p.ValorTotal
FROM dbo.Pedidos AS p
WHERE YEAR(p.DataPedido) = @Ano
ORDER BY p.DataPedido, p.PedidoID;
SET STATISTICS PROFILE OFF;

PRINT 'Consulta B medida diretamente: intervalo semiaberto';
SET STATISTICS PROFILE ON;
SELECT p.PedidoID, p.ClienteID, p.DataPedido, p.StatusPedido, p.ValorTotal
FROM dbo.Pedidos AS p
WHERE p.DataPedido >= @DataInicial
  AND p.DataPedido < @DataFinal
ORDER BY p.DataPedido, p.PedidoID;
SET STATISTICS PROFILE OFF;

/* As consultas abaixo materializam os conjuntos apenas para conferir igualdade. */
SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
DECLARE @ConsultaAno TABLE
(
    PedidoID int NOT NULL PRIMARY KEY,
    DataPedido datetime2(0) NOT NULL,
    StatusPedido nvarchar(20) NOT NULL,
    ValorTotal decimal(12,2) NOT NULL
);
DECLARE @ConsultaIntervalo TABLE
(
    PedidoID int NOT NULL PRIMARY KEY,
    DataPedido datetime2(0) NOT NULL,
    StatusPedido nvarchar(20) NOT NULL,
    ValorTotal decimal(12,2) NOT NULL
);

INSERT INTO @ConsultaAno (PedidoID, DataPedido, StatusPedido, ValorTotal)
SELECT p.PedidoID, p.DataPedido, p.StatusPedido, p.ValorTotal
FROM dbo.Pedidos AS p
WHERE YEAR(p.DataPedido) = @Ano;

INSERT INTO @ConsultaIntervalo (PedidoID, DataPedido, StatusPedido, ValorTotal)
SELECT p.PedidoID, p.DataPedido, p.StatusPedido, p.ValorTotal
FROM dbo.Pedidos AS p
WHERE p.DataPedido >= @DataInicial
  AND p.DataPedido < @DataFinal;

IF EXISTS
(
    SELECT PedidoID, DataPedido, StatusPedido, ValorTotal FROM @ConsultaAno
    EXCEPT
    SELECT PedidoID, DataPedido, StatusPedido, ValorTotal FROM @ConsultaIntervalo
)
OR EXISTS
(
    SELECT PedidoID, DataPedido, StatusPedido, ValorTotal FROM @ConsultaIntervalo
    EXCEPT
    SELECT PedidoID, DataPedido, StatusPedido, ValorTotal FROM @ConsultaAno
)
    THROW 51131, 'Validacao R7: as consultas A e B retornaram conjuntos diferentes.', 1;

SELECT N'YEAR' AS Consulta, COUNT(*) AS LinhasRetornadas FROM @ConsultaAno
UNION ALL
SELECT N'Intervalo', COUNT(*) FROM @ConsultaIntervalo;

/* 7.3 - Indice solicitado, sem remover indices existentes. */
IF NOT EXISTS
(
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'dbo.Pedidos')
      AND name = N'IX_Pedidos_Cliente_Data'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_Pedidos_Cliente_Data
        ON dbo.Pedidos (ClienteID, DataPedido)
        INCLUDE (StatusPedido, ValorTotal);
END;

PRINT 'Consulta de pedidos por cliente e periodo depois do indice';
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
SET STATISTICS PROFILE ON;
SELECT p.PedidoID, p.DataPedido, p.StatusPedido, p.ValorTotal
FROM dbo.Pedidos AS p
WHERE p.ClienteID = @ClienteID
  AND p.DataPedido >= @DataInicial
  AND p.DataPedido < @DataFinal
ORDER BY p.DataPedido;
SET STATISTICS PROFILE OFF;

/* 7.4 - Filtros somente por cliente, somente por data e pelos dois campos. */
PRINT 'Filtro por ClienteID';
SET STATISTICS PROFILE ON;
SELECT p.PedidoID, p.DataPedido, p.StatusPedido, p.ValorTotal
FROM dbo.Pedidos AS p
WHERE p.ClienteID = @ClienteID;
SET STATISTICS PROFILE OFF;

PRINT 'Filtro somente por DataPedido';
SET STATISTICS PROFILE ON;
SELECT p.PedidoID, p.DataPedido, p.StatusPedido, p.ValorTotal
FROM dbo.Pedidos AS p
WHERE p.DataPedido >= @DataInicial
  AND p.DataPedido < @DataFinal;
SET STATISTICS PROFILE OFF;

PRINT 'Filtro combinado por ClienteID e DataPedido';
SET STATISTICS PROFILE ON;
SELECT p.PedidoID, p.DataPedido, p.StatusPedido, p.ValorTotal
FROM dbo.Pedidos AS p
WHERE p.ClienteID = @ClienteID
  AND p.DataPedido >= @DataInicial
  AND p.DataPedido < @DataFinal;
SET STATISTICS PROFILE OFF;

PRINT 'Estatisticas do indice IX_Pedidos_Cliente_Data';
DBCC SHOW_STATISTICS (N'dbo.Pedidos', N'IX_Pedidos_Cliente_Data');

/* 7.5 - Consulta de produtos vendidos com GROUP BY e JOIN. */
PRINT 'Produtos vendidos agrupados por produto';
SET STATISTICS PROFILE ON;
SELECT pr.ProdutoID, pr.Nome AS Produto,
       SUM(ip.Quantidade) AS QuantidadeVendida,
       CONVERT(decimal(12,2), SUM(ip.Quantidade * ip.PrecoUnitario)) AS ValorVendido
FROM dbo.ItensPedido AS ip
INNER JOIN dbo.Produtos AS pr
    ON pr.ProdutoID = ip.ProdutoID
GROUP BY pr.ProdutoID, pr.Nome
ORDER BY QuantidadeVendida DESC, pr.Nome;
SET STATISTICS PROFILE OFF;

/*
    Sugestao para analise, NAO executada:
    CREATE NONCLUSTERED INDEX IX_ItensPedido_Produto
        ON dbo.ItensPedido (ProdutoID)
        INCLUDE (Quantidade, PrecoUnitario);
    Um indice acelera leituras seletivas, mas ocupa espaco e aumenta o trabalho
    de INSERT, UPDATE e DELETE nas tabelas que o mantem.
*/
PRINT 'Sugestao de indice para ItensPedido registrada apenas como comentario; nao criada.';

SET STATISTICS PROFILE OFF;
SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;

SELECT i.name AS NomeIndice,
       i.type_desc AS TipoIndice,
       i.is_unique AS Unico,
       i.is_primary_key AS ChavePrimaria
FROM sys.indexes AS i
WHERE i.object_id = OBJECT_ID(N'dbo.Pedidos')
  AND i.index_id > 0
ORDER BY i.index_id;

IF NOT EXISTS
(
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'dbo.Pedidos')
      AND name = N'IX_Pedidos_Cliente_Data'
)
    THROW 51132, 'Validacao R7: o indice obrigatorio nao foi encontrado.', 1;

PRINT 'Roteiro 7 executado; compare os operadores e estatisticas registrados.';
GO
