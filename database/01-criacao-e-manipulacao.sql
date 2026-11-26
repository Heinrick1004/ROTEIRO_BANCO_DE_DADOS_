/*
    LojaVirtual | Roteiro 1: criacao e manipulacao do banco
    Execute depois de 00-verificacao-ambiente.sql.
    O script e reexecutavel: nao apaga o banco, tabelas nem dados existentes.
*/

USE [master];
GO

IF DB_ID(N'LojaVirtual') IS NULL
BEGIN
    CREATE DATABASE [LojaVirtual];
    PRINT 'Banco LojaVirtual criado.';
END;
ELSE
    PRINT 'Banco LojaVirtual ja existia; nenhum banco foi removido.';
GO

USE [LojaVirtual];
GO
SET NOCOUNT ON;

/* 1.1 - Tabelas principais e integridade referencial */
IF OBJECT_ID(N'dbo.Clientes', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Clientes
    (
        ClienteID int IDENTITY(1,1) NOT NULL,
        Nome nvarchar(120) NOT NULL,
        Email nvarchar(254) NOT NULL,
        Cidade nvarchar(100) NOT NULL,
        Estado char(2) NOT NULL,
        DataCadastro datetime2(0) NOT NULL
            CONSTRAINT DF_Clientes_DataCadastro DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT PK_Clientes PRIMARY KEY CLUSTERED (ClienteID),
        CONSTRAINT UQ_Clientes_Email UNIQUE (Email),
        CONSTRAINT CK_Clientes_Estado CHECK (LEN(Estado) = 2)
    );
END;
GO

IF OBJECT_ID(N'dbo.Categorias', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Categorias
    (
        CategoriaID int IDENTITY(1,1) NOT NULL,
        Nome nvarchar(100) NOT NULL,
        CONSTRAINT PK_Categorias PRIMARY KEY CLUSTERED (CategoriaID),
        CONSTRAINT UQ_Categorias_Nome UNIQUE (Nome)
    );
END;
GO

IF OBJECT_ID(N'dbo.Produtos', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Produtos
    (
        ProdutoID int IDENTITY(1,1) NOT NULL,
        CategoriaID int NOT NULL,
        Nome nvarchar(150) NOT NULL,
        Preco decimal(10,2) NOT NULL,
        Estoque int NOT NULL,
        Ativo bit NOT NULL
            CONSTRAINT DF_Produtos_Ativo DEFAULT (1),
        CONSTRAINT PK_Produtos PRIMARY KEY CLUSTERED (ProdutoID),
        CONSTRAINT UQ_Produtos_Nome UNIQUE (Nome),
        CONSTRAINT CK_Produtos_Preco CHECK (Preco >= 0),
        CONSTRAINT CK_Produtos_Estoque CHECK (Estoque >= 0),
        CONSTRAINT FK_Produtos_Categorias FOREIGN KEY (CategoriaID)
            REFERENCES dbo.Categorias (CategoriaID)
    );
END;
GO

IF OBJECT_ID(N'dbo.Pedidos', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Pedidos
    (
        PedidoID int IDENTITY(1,1) NOT NULL,
        ClienteID int NOT NULL,
        DataPedido datetime2(0) NOT NULL
            CONSTRAINT DF_Pedidos_DataPedido DEFAULT (SYSUTCDATETIME()),
        StatusPedido nvarchar(20) NOT NULL
            CONSTRAINT DF_Pedidos_StatusPedido DEFAULT (N'Pendente'),
        ValorTotal decimal(12,2) NOT NULL
            CONSTRAINT DF_Pedidos_ValorTotal DEFAULT (0),
        CONSTRAINT PK_Pedidos PRIMARY KEY CLUSTERED (PedidoID),
        CONSTRAINT CK_Pedidos_Status CHECK (StatusPedido IN (N'Pendente', N'Pago', N'Cancelado')),
        CONSTRAINT CK_Pedidos_ValorTotal CHECK (ValorTotal >= 0),
        CONSTRAINT FK_Pedidos_Clientes FOREIGN KEY (ClienteID)
            REFERENCES dbo.Clientes (ClienteID)
    );
END;
GO

IF OBJECT_ID(N'dbo.ItensPedido', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.ItensPedido
    (
        ItemPedidoID int IDENTITY(1,1) NOT NULL,
        PedidoID int NOT NULL,
        ProdutoID int NOT NULL,
        Quantidade int NOT NULL,
        PrecoUnitario decimal(10,2) NOT NULL,
        CONSTRAINT PK_ItensPedido PRIMARY KEY CLUSTERED (ItemPedidoID),
        CONSTRAINT CK_ItensPedido_Quantidade CHECK (Quantidade > 0),
        CONSTRAINT CK_ItensPedido_PrecoUnitario CHECK (PrecoUnitario >= 0),
        CONSTRAINT FK_ItensPedido_Pedidos FOREIGN KEY (PedidoID)
            REFERENCES dbo.Pedidos (PedidoID),
        CONSTRAINT FK_ItensPedido_Produtos FOREIGN KEY (ProdutoID)
            REFERENCES dbo.Produtos (ProdutoID)
    );
END;
GO

/* 1.2 - Dados de demonstracao: insercoes protegidas contra duplicacao */
INSERT INTO dbo.Categorias (Nome)
SELECT v.Nome
FROM (VALUES (N'Informática'), (N'Acessórios'), (N'Escritório')) AS v(Nome)
WHERE NOT EXISTS
(
    SELECT 1
    FROM dbo.Categorias AS c
    WHERE c.Nome = v.Nome
);

INSERT INTO dbo.Clientes (Nome, Email, Cidade, Estado)
SELECT v.Nome, v.Email, v.Cidade, v.Estado
FROM
(
    VALUES
        (N'Ana Souza', N'ana.souza@lojavirtual.local', N'Campinas', 'SP'),
        (N'Bruno Lima', N'bruno.lima@lojavirtual.local', N'Niterói', 'RJ'),
        (N'Carla Mendes', N'carla.mendes@lojavirtual.local', N'Curitiba', 'PR')
) AS v(Nome, Email, Cidade, Estado)
WHERE NOT EXISTS
(
    SELECT 1
    FROM dbo.Clientes AS c
    WHERE c.Email = v.Email
);

INSERT INTO dbo.Produtos (CategoriaID, Nome, Preco, Estoque, Ativo)
SELECT c.CategoriaID, v.Nome, v.Preco, v.Estoque, 1
FROM
(
    VALUES
        (N'Informática', N'Notebook Pro',       CONVERT(decimal(10,2), 3500.00), 10),
        (N'Informática', N'Monitor 24',         CONVERT(decimal(10,2),  999.00),  8),
        (N'Informática', N'Webcam HD',          CONVERT(decimal(10,2),  199.00),  7),
        (N'Acessórios',  N'Mouse Wireless',     CONVERT(decimal(10,2),   89.00), 20),
        (N'Acessórios',  N'Teclado Mecânico',   CONVERT(decimal(10,2),  179.00), 15),
        (N'Acessórios',  N'Headset USB',        CONVERT(decimal(10,2),  249.00),  4),
        (N'Escritório',  N'Cadeira Escritório', CONVERT(decimal(10,2),  499.90),  6),
        (N'Escritório',  N'Luminária de Mesa',  CONVERT(decimal(10,2),   79.90), 12)
) AS v(CategoriaNome, Nome, Preco, Estoque)
INNER JOIN dbo.Categorias AS c
    ON c.Nome = v.CategoriaNome
WHERE NOT EXISTS
(
    SELECT 1
    FROM dbo.Produtos AS p
    WHERE p.Nome = v.Nome
);

INSERT INTO dbo.Pedidos (ClienteID, DataPedido, StatusPedido, ValorTotal)
SELECT c.ClienteID, v.DataPedido, N'Pendente', v.ValorTotal
FROM
(
    VALUES
        (N'ana.souza@lojavirtual.local',   CONVERT(datetime2(0), '2026-01-05T10:30:00', 126), CONVERT(decimal(12,2),  357.00)),
        (N'bruno.lima@lojavirtual.local',  CONVERT(datetime2(0), '2026-02-14T14:00:00', 126), CONVERT(decimal(12,2), 4499.00)),
        (N'carla.mendes@lojavirtual.local',CONVERT(datetime2(0), '2026-03-20T09:15:00', 126), CONVERT(decimal(12,2),  999.80))
) AS v(Email, DataPedido, ValorTotal)
INNER JOIN dbo.Clientes AS c
    ON c.Email = v.Email
WHERE NOT EXISTS
(
    SELECT 1
    FROM dbo.Pedidos AS p
    WHERE p.ClienteID = c.ClienteID
      AND p.DataPedido = v.DataPedido
);

/* O preco registrado no item e o preco historico da venda. */
INSERT INTO dbo.ItensPedido (PedidoID, ProdutoID, Quantidade, PrecoUnitario)
SELECT p.PedidoID, pr.ProdutoID, v.Quantidade, v.PrecoUnitario
FROM
(
    VALUES
        (N'ana.souza@lojavirtual.local',    CONVERT(datetime2(0), '2026-01-05T10:30:00', 126), N'Mouse Wireless',     2, CONVERT(decimal(10,2),  89.00)),
        (N'ana.souza@lojavirtual.local',    CONVERT(datetime2(0), '2026-01-05T10:30:00', 126), N'Teclado Mecânico',   1, CONVERT(decimal(10,2), 179.00)),
        (N'bruno.lima@lojavirtual.local',   CONVERT(datetime2(0), '2026-02-14T14:00:00', 126), N'Notebook Pro',       1, CONVERT(decimal(10,2),3500.00)),
        (N'bruno.lima@lojavirtual.local',   CONVERT(datetime2(0), '2026-02-14T14:00:00', 126), N'Monitor 24',         1, CONVERT(decimal(10,2), 999.00)),
        (N'carla.mendes@lojavirtual.local', CONVERT(datetime2(0), '2026-03-20T09:15:00', 126), N'Cadeira Escritório', 2, CONVERT(decimal(10,2), 499.90))
) AS v(Email, DataPedido, NomeProduto, Quantidade, PrecoUnitario)
INNER JOIN dbo.Clientes AS c
    ON c.Email = v.Email
INNER JOIN dbo.Pedidos AS p
    ON p.ClienteID = c.ClienteID
   AND p.DataPedido = v.DataPedido
INNER JOIN dbo.Produtos AS pr
    ON pr.Nome = v.NomeProduto
WHERE NOT EXISTS
(
    SELECT 1
    FROM dbo.ItensPedido AS ip
    WHERE ip.PedidoID = p.PedidoID
      AND ip.ProdutoID = pr.ProdutoID
);

/* 1.3 - Atualizacoes demonstrativas idempotentes */
DECLARE @LinhasAfetadas int;

UPDATE dbo.Produtos
SET Estoque = Estoque + 10
WHERE Nome = N'Mouse Wireless'
  AND Estoque = 20;
SET @LinhasAfetadas = @@ROWCOUNT;
PRINT CONCAT('Ajuste de estoque aplicado ao Mouse Wireless: ', @LinhasAfetadas, ' linha(s).');

UPDATE dbo.Produtos
SET Preco = 189.00
WHERE Nome = N'Teclado Mecânico'
  AND Preco = 179.00;
SET @LinhasAfetadas = @@ROWCOUNT;
PRINT CONCAT('Alteracao de preco do Teclado Mecanico: ', @LinhasAfetadas, ' linha(s).');

UPDATE dbo.Clientes
SET Cidade = N'São Paulo'
WHERE Email = N'ana.souza@lojavirtual.local'
  AND Cidade = N'Campinas';
SET @LinhasAfetadas = @@ROWCOUNT;
PRINT CONCAT('Alteracao da cidade da cliente Ana Souza: ', @LinhasAfetadas, ' linha(s).');

UPDATE dbo.Produtos
SET Ativo = 0
WHERE Nome = N'Webcam HD'
  AND Ativo = 1;
SET @LinhasAfetadas = @@ROWCOUNT;
PRINT CONCAT('Desativacao da Webcam HD: ', @LinhasAfetadas, ' linha(s).');

/* 1.4 - Consultas obrigatorias */
PRINT 'Clientes em ordem alfabetica';
SELECT ClienteID, Nome, Email, Cidade, Estado, DataCadastro
FROM dbo.Clientes
ORDER BY Nome;

PRINT 'Produtos ativos com preco inferior a R$ 500,00';
SELECT ProdutoID, Nome, Preco, Estoque
FROM dbo.Produtos
WHERE Ativo = 1
  AND Preco < 500.00
ORDER BY Preco, Nome;

PRINT 'Produtos e categorias (INNER JOIN)';
SELECT p.ProdutoID, p.Nome AS Produto, c.Nome AS Categoria, p.Preco, p.Estoque, p.Ativo
FROM dbo.Produtos AS p
INNER JOIN dbo.Categorias AS c
    ON c.CategoriaID = p.CategoriaID
ORDER BY c.Nome, p.Nome;

PRINT 'Pedidos com nome do cliente';
SELECT p.PedidoID, c.Nome AS Cliente, p.DataPedido, p.StatusPedido, p.ValorTotal
FROM dbo.Pedidos AS p
INNER JOIN dbo.Clientes AS c
    ON c.ClienteID = p.ClienteID
ORDER BY p.DataPedido;

PRINT 'Subtotal de cada item do pedido';
SELECT ip.ItemPedidoID, ip.PedidoID, pr.Nome AS Produto,
       ip.Quantidade, ip.PrecoUnitario,
       CONVERT(decimal(12,2), ip.Quantidade * ip.PrecoUnitario) AS Subtotal
FROM dbo.ItensPedido AS ip
INNER JOIN dbo.Produtos AS pr
    ON pr.ProdutoID = ip.ProdutoID
ORDER BY ip.PedidoID, ip.ItemPedidoID;

PRINT 'Valor dos pedidos por cliente';
SELECT c.ClienteID, c.Nome AS Cliente,
       COUNT(p.PedidoID) AS QuantidadePedidos,
       CONVERT(decimal(12,2), COALESCE(SUM(p.ValorTotal), 0)) AS ValorTotalPedidos
FROM dbo.Clientes AS c
LEFT JOIN dbo.Pedidos AS p
    ON p.ClienteID = c.ClienteID
GROUP BY c.ClienteID, c.Nome
ORDER BY c.Nome;

/* 1.5 - Exclusao controlada de cliente sem pedidos */
IF NOT EXISTS
(
    SELECT 1
    FROM dbo.Clientes
    WHERE Email = N'teste.exclusao@lojavirtual.local'
)
BEGIN
    INSERT INTO dbo.Clientes (Nome, Email, Cidade, Estado)
    VALUES (N'Cliente Teste Exclusão', N'teste.exclusao@lojavirtual.local', N'Santos', 'SP');
END;

DECLARE @ClienteTesteID int;
DECLARE @LinhasRemovidas int;

SELECT @ClienteTesteID = ClienteID
FROM dbo.Clientes
WHERE Email = N'teste.exclusao@lojavirtual.local';

SELECT ClienteID, Nome, Email
FROM dbo.Clientes
WHERE ClienteID = @ClienteTesteID
  AND Email = N'teste.exclusao@lojavirtual.local';

IF EXISTS
(
    SELECT 1
    FROM dbo.Pedidos
    WHERE ClienteID = @ClienteTesteID
)
    THROW 51010, 'O cliente de teste possui pedidos; a exclusao foi cancelada.', 1;

DELETE FROM dbo.Clientes
WHERE ClienteID = @ClienteTesteID
  AND Email = N'teste.exclusao@lojavirtual.local';
SET @LinhasRemovidas = @@ROWCOUNT;

SELECT @LinhasRemovidas AS LinhasRemovidas;

/* 1.6 - Validacoes de dados, totais e estrutura */
IF (SELECT COUNT(*) FROM dbo.Categorias) < 3
    THROW 51011, 'Validacao R1: existem menos de tres categorias.', 1;
IF (SELECT COUNT(*) FROM dbo.Clientes) < 3
    THROW 51012, 'Validacao R1: existem menos de tres clientes.', 1;
IF (SELECT COUNT(*) FROM dbo.Produtos) < 6
    THROW 51013, 'Validacao R1: existem menos de seis produtos.', 1;
IF (SELECT COUNT(*) FROM dbo.Pedidos) < 3
    THROW 51014, 'Validacao R1: existem menos de tres pedidos.', 1;
IF (SELECT COUNT(*) FROM dbo.ItensPedido) < 5
    THROW 51015, 'Validacao R1: existem menos de cinco itens de pedido.', 1;
IF EXISTS
(
    SELECT 1
    FROM dbo.Pedidos AS p
    WHERE p.ValorTotal <> COALESCE
    (
        (
            SELECT SUM(CONVERT(decimal(12,2), ip.Quantidade * ip.PrecoUnitario))
            FROM dbo.ItensPedido AS ip
            WHERE ip.PedidoID = p.PedidoID
        ),
        0
    )
)
    THROW 51016, 'Validacao R1: existe pedido cujo total difere da soma dos itens.', 1;
IF (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_disabled = 0) < 4
    THROW 51017, 'Validacao R1: nao foram encontradas todas as chaves estrangeiras habilitadas.', 1;

SELECT N'Clientes' AS Tabela, COUNT_BIG(*) AS Quantidade FROM dbo.Clientes
UNION ALL SELECT N'Categorias', COUNT_BIG(*) FROM dbo.Categorias
UNION ALL SELECT N'Produtos', COUNT_BIG(*) FROM dbo.Produtos
UNION ALL SELECT N'Pedidos', COUNT_BIG(*) FROM dbo.Pedidos
UNION ALL SELECT N'ItensPedido', COUNT_BIG(*) FROM dbo.ItensPedido;

PRINT 'Roteiro 1 executado sem falhas nas validacoes incluidas no script.';
GO
