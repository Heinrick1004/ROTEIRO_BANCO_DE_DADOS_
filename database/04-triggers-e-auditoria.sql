/*
    LojaVirtual | Roteiro 4: triggers, auditoria e estoque
    Execute depois dos Roteiros 0 a 3.
*/
USE [LojaVirtual];
GO
SET NOCOUNT ON;
GO

/* 4.1 - Historico de alteracoes reais de preco. */
IF OBJECT_ID(N'dbo.AuditoriaPrecos', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.AuditoriaPrecos
    (
        AuditoriaID int IDENTITY(1,1) NOT NULL,
        ProdutoID int NOT NULL,
        PrecoAnterior decimal(10,2) NOT NULL,
        PrecoNovo decimal(10,2) NOT NULL,
        DataAlteracao datetime2(0) NOT NULL
            CONSTRAINT DF_AuditoriaPrecos_DataAlteracao DEFAULT (SYSUTCDATETIME()),
        UsuarioBanco sysname NOT NULL
            CONSTRAINT DF_AuditoriaPrecos_UsuarioBanco DEFAULT (SUSER_SNAME()),
        CONSTRAINT PK_AuditoriaPrecos PRIMARY KEY CLUSTERED (AuditoriaID),
        CONSTRAINT CK_AuditoriaPrecos_PrecoAnterior CHECK (PrecoAnterior >= 0),
        CONSTRAINT CK_AuditoriaPrecos_PrecoNovo CHECK (PrecoNovo >= 0),
        CONSTRAINT FK_AuditoriaPrecos_Produtos FOREIGN KEY (ProdutoID)
            REFERENCES dbo.Produtos (ProdutoID)
    );
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_AuditarPrecoProduto
ON dbo.Produtos
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT UPDATE(Preco)
        RETURN;

    INSERT INTO dbo.AuditoriaPrecos
        (ProdutoID, PrecoAnterior, PrecoNovo, DataAlteracao, UsuarioBanco)
    SELECT i.ProdutoID, d.Preco, i.Preco, SYSUTCDATETIME(), SUSER_SNAME()
    FROM inserted AS i
    INNER JOIN deleted AS d
        ON d.ProdutoID = i.ProdutoID
    WHERE i.Preco <> d.Preco;
END;
GO

/* 4.2 - Pagamento reduz estoque uma vez, por transicao de status. */
CREATE OR ALTER TRIGGER dbo.trg_ValidarEstoquePedido
ON dbo.Pedidos
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT UPDATE(StatusPedido)
        RETURN;

    DECLARE @PedidosPagamento TABLE
    (
        PedidoID int NOT NULL PRIMARY KEY
    );

    INSERT INTO @PedidosPagamento (PedidoID)
    SELECT i.PedidoID
    FROM inserted AS i
    INNER JOIN deleted AS d
        ON d.PedidoID = i.PedidoID
    WHERE i.StatusPedido = N'Pago'
      AND d.StatusPedido <> N'Pago';

    IF NOT EXISTS (SELECT 1 FROM @PedidosPagamento)
        RETURN;

    DECLARE @Necessidade TABLE
    (
        ProdutoID int NOT NULL PRIMARY KEY,
        Quantidade bigint NOT NULL
    );

    INSERT INTO @Necessidade (ProdutoID, Quantidade)
    SELECT ip.ProdutoID, SUM(CONVERT(bigint, ip.Quantidade))
    FROM dbo.ItensPedido AS ip
    INNER JOIN @PedidosPagamento AS pp
        ON pp.PedidoID = ip.PedidoID
    GROUP BY ip.ProdutoID;

    /* UPDLOCK/HOLDLOCK serializam a leitura e a alteracao do estoque. */
    IF EXISTS
    (
        SELECT 1
        FROM @Necessidade AS n
        INNER JOIN dbo.Produtos AS p WITH (UPDLOCK, HOLDLOCK)
            ON p.ProdutoID = n.ProdutoID
        WHERE CONVERT(bigint, p.Estoque) < n.Quantidade
    )
        THROW 51050, 'Pagamento rejeitado: estoque insuficiente para um ou mais produtos.', 1;

    DECLARE @ProdutosNecessarios int = (SELECT COUNT(*) FROM @Necessidade);
    DECLARE @ProdutosAtualizados int;

    UPDATE p
    SET Estoque = p.Estoque - CONVERT(int, n.Quantidade)
    FROM dbo.Produtos AS p
    INNER JOIN @Necessidade AS n
        ON n.ProdutoID = p.ProdutoID
    WHERE CONVERT(bigint, p.Estoque) >= n.Quantidade;

    SET @ProdutosAtualizados = @@ROWCOUNT;

    IF @ProdutosAtualizados <> @ProdutosNecessarios
        THROW 51051, 'Pagamento rejeitado: o estoque mudou durante a validacao.', 1;
END;
GO

/* 4.3 - Testes de auditoria: estoque isolado nao e auditado. */
DECLARE @MouseID int;
DECLARE @TecladoID int;
DECLARE @ClienteDiegoID int;
DECLARE @PedidoAnaID int;
DECLARE @PedidoBrunoID int;
DECLARE @PedidoCarlaID int;
DECLARE @PedidoSemEstoqueID int;
DECLARE @LinhasAfetadas int;
DECLARE @ErroTeste int;

SELECT @MouseID = ProdutoID FROM dbo.Produtos WHERE Nome = N'Mouse Wireless';
SELECT @TecladoID = ProdutoID FROM dbo.Produtos WHERE Nome = N'Teclado Mecânico';
SELECT @ClienteDiegoID = ClienteID FROM dbo.Clientes WHERE Email = N'diego.alves@lojavirtual.local';

IF @MouseID IS NULL OR @TecladoID IS NULL OR @ClienteDiegoID IS NULL
    THROW 51052, 'Validacao R4: dados de demonstracao necessarios nao encontrados.', 1;

DECLARE @AuditoriasAntes int;
DECLARE @AuditoriasDepois int;

BEGIN TRY
    BEGIN TRANSACTION;
    SELECT @AuditoriasAntes = COUNT(*) FROM dbo.AuditoriaPrecos;

    UPDATE dbo.Produtos
    SET Estoque = Estoque + 1
    WHERE ProdutoID = @MouseID;
    SET @LinhasAfetadas = @@ROWCOUNT;

    SELECT @AuditoriasDepois = COUNT(*) FROM dbo.AuditoriaPrecos;
    IF @LinhasAfetadas <> 1 OR @AuditoriasDepois <> @AuditoriasAntes
        THROW 51053, 'Teste R4 falhou: alteracao somente de estoque nao deve gerar auditoria de preco.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
PRINT 'Alteracao somente de estoque nao gerou auditoria; estoque de teste revertido.';

/* Uma alteracao real de preco deve registrar o valor anterior e o novo. */
DECLARE @PrecoMouse decimal(10,2);
SELECT @PrecoMouse = Preco FROM dbo.Produtos WHERE ProdutoID = @MouseID;

IF @PrecoMouse = 95.00
BEGIN
    UPDATE dbo.Produtos
    SET Preco = 96.00
    WHERE ProdutoID = @MouseID
      AND Preco = 95.00;
END;

IF NOT EXISTS
(
    SELECT 1
    FROM dbo.AuditoriaPrecos
    WHERE ProdutoID = @MouseID
      AND PrecoAnterior = 95.00
      AND PrecoNovo = 96.00
)
    THROW 51054, 'Teste R4 falhou: a alteracao real de preco nao foi auditada.', 1;

/* Um unico UPDATE altera dois produtos; inserted/deleted sao tratados como conjuntos. */
UPDATE dbo.Produtos
SET Preco = CASE
                WHEN ProdutoID = @MouseID THEN 97.00
                WHEN ProdutoID = @TecladoID THEN 190.00
            END
WHERE (ProdutoID = @MouseID AND Preco = 96.00)
   OR (ProdutoID = @TecladoID AND Preco = 189.00);

IF NOT EXISTS
(
    SELECT 1 FROM dbo.AuditoriaPrecos
    WHERE ProdutoID = @MouseID AND PrecoAnterior = 96.00 AND PrecoNovo = 97.00
)
OR NOT EXISTS
(
    SELECT 1 FROM dbo.AuditoriaPrecos
    WHERE ProdutoID = @TecladoID AND PrecoAnterior = 189.00 AND PrecoNovo = 190.00
)
    THROW 51055, 'Teste R4 falhou: o UPDATE com dois produtos nao foi auditado por completo.', 1;

SELECT AuditoriaID, ProdutoID, PrecoAnterior, PrecoNovo, DataAlteracao
FROM dbo.AuditoriaPrecos
WHERE ProdutoID IN (@MouseID, @TecladoID)
ORDER BY AuditoriaID;

/* 4.4 - Pedido de teste com dois itens do mesmo produto, totalizando seis unidades. */
IF NOT EXISTS
(
    SELECT 1
    FROM dbo.Pedidos
    WHERE ClienteID = @ClienteDiegoID
      AND DataPedido = CONVERT(datetime2(0), '2026-04-01T12:00:00', 126)
)
BEGIN
    INSERT INTO dbo.Pedidos (ClienteID, DataPedido, StatusPedido, ValorTotal)
    VALUES
    (
        @ClienteDiegoID,
        CONVERT(datetime2(0), '2026-04-01T12:00:00', 126),
        N'Pendente',
        1494.00
    );
END;

SELECT @PedidoSemEstoqueID = PedidoID
FROM dbo.Pedidos
WHERE ClienteID = @ClienteDiegoID
  AND DataPedido = CONVERT(datetime2(0), '2026-04-01T12:00:00', 126);

DECLARE @HeadsetID int;
SELECT @HeadsetID = ProdutoID FROM dbo.Produtos WHERE Nome = N'Headset USB';

IF @HeadsetID IS NULL OR @PedidoSemEstoqueID IS NULL
    THROW 51056, 'Validacao R4: produto ou pedido de teste de estoque nao encontrado.', 1;

DECLARE @ItensTeste int;
SELECT @ItensTeste = COUNT(*)
FROM dbo.ItensPedido
WHERE PedidoID = @PedidoSemEstoqueID
  AND ProdutoID = @HeadsetID;

IF @ItensTeste = 0
BEGIN
    INSERT INTO dbo.ItensPedido (PedidoID, ProdutoID, Quantidade, PrecoUnitario)
    VALUES (@PedidoSemEstoqueID, @HeadsetID, 3, 249.00),
           (@PedidoSemEstoqueID, @HeadsetID, 3, 249.00);
END;
IF @ItensTeste NOT IN (0, 2)
    THROW 51057, 'Validacao R4: o pedido de teste deve possuir dois itens do mesmo produto.', 1;

/* 4.5 - Pagamento valido, repeticao e pagamento em lote de dois pedidos. */
SELECT @PedidoAnaID = p.PedidoID
FROM dbo.Pedidos AS p
INNER JOIN dbo.Clientes AS c ON c.ClienteID = p.ClienteID
WHERE c.Email = N'ana.souza@lojavirtual.local'
  AND p.DataPedido = CONVERT(datetime2(0), '2026-01-05T10:30:00', 126);

SELECT @PedidoBrunoID = p.PedidoID
FROM dbo.Pedidos AS p
INNER JOIN dbo.Clientes AS c ON c.ClienteID = p.ClienteID
WHERE c.Email = N'bruno.lima@lojavirtual.local'
  AND p.DataPedido = CONVERT(datetime2(0), '2026-02-14T14:00:00', 126);

SELECT @PedidoCarlaID = p.PedidoID
FROM dbo.Pedidos AS p
INNER JOIN dbo.Clientes AS c ON c.ClienteID = p.ClienteID
WHERE c.Email = N'carla.mendes@lojavirtual.local'
  AND p.DataPedido = CONVERT(datetime2(0), '2026-03-20T09:15:00', 126);

IF @PedidoAnaID IS NULL OR @PedidoBrunoID IS NULL OR @PedidoCarlaID IS NULL
    THROW 51058, 'Validacao R4: pedidos de demonstracao necessarios nao encontrados.', 1;

DECLARE @StatusAna nvarchar(20);
DECLARE @EstoqueMouseAntes int;
DECLARE @EstoqueTecladoAntes int;
DECLARE @EstoqueMouseDepois int;
DECLARE @EstoqueTecladoDepois int;

SELECT @StatusAna = StatusPedido FROM dbo.Pedidos WHERE PedidoID = @PedidoAnaID;
IF @StatusAna = N'Pendente'
BEGIN
    SELECT @EstoqueMouseAntes = Estoque FROM dbo.Produtos WHERE ProdutoID = @MouseID;
    SELECT @EstoqueTecladoAntes = Estoque FROM dbo.Produtos WHERE ProdutoID = @TecladoID;

    UPDATE dbo.Pedidos SET StatusPedido = N'Pago' WHERE PedidoID = @PedidoAnaID;

    SELECT @EstoqueMouseDepois = Estoque FROM dbo.Produtos WHERE ProdutoID = @MouseID;
    SELECT @EstoqueTecladoDepois = Estoque FROM dbo.Produtos WHERE ProdutoID = @TecladoID;
    IF @EstoqueMouseDepois <> @EstoqueMouseAntes - 2
       OR @EstoqueTecladoDepois <> @EstoqueTecladoAntes - 1
        THROW 51059, 'Teste R4 falhou: o pagamento valido nao reduziu as quantidades corretas.', 1;
END;
ELSE IF @StatusAna <> N'Pago'
    THROW 51060, 'Validacao R4: o pedido de teste de Ana nao esta Pendente nem Pago.', 1;

/* Atualizar novamente um pedido ja Pago nao pode reduzir estoque outra vez. */
SELECT @EstoqueMouseAntes = Estoque FROM dbo.Produtos WHERE ProdutoID = @MouseID;
SELECT @EstoqueTecladoAntes = Estoque FROM dbo.Produtos WHERE ProdutoID = @TecladoID;
UPDATE dbo.Pedidos SET StatusPedido = N'Pago' WHERE PedidoID = @PedidoAnaID;
SELECT @EstoqueMouseDepois = Estoque FROM dbo.Produtos WHERE ProdutoID = @MouseID;
SELECT @EstoqueTecladoDepois = Estoque FROM dbo.Produtos WHERE ProdutoID = @TecladoID;
IF @EstoqueMouseDepois <> @EstoqueMouseAntes OR @EstoqueTecladoDepois <> @EstoqueTecladoAntes
    THROW 51061, 'Teste R4 falhou: o pedido repetido reduziu estoque novamente.', 1;

DECLARE @StatusBruno nvarchar(20);
DECLARE @StatusCarla nvarchar(20);
SELECT @StatusBruno = StatusPedido FROM dbo.Pedidos WHERE PedidoID = @PedidoBrunoID;
SELECT @StatusCarla = StatusPedido FROM dbo.Pedidos WHERE PedidoID = @PedidoCarlaID;

IF @StatusBruno = N'Pendente' AND @StatusCarla = N'Pendente'
BEGIN
    DECLARE @EstoqueNotebookAntes int;
    DECLARE @EstoqueMonitorAntes int;
    DECLARE @EstoqueCadeiraAntes int;
    DECLARE @NotebookID int;
    DECLARE @MonitorID int;
    DECLARE @CadeiraID int;

    SELECT @NotebookID = ProdutoID FROM dbo.Produtos WHERE Nome = N'Notebook Pro';
    SELECT @MonitorID = ProdutoID FROM dbo.Produtos WHERE Nome = N'Monitor 24';
    SELECT @CadeiraID = ProdutoID FROM dbo.Produtos WHERE Nome = N'Cadeira Escritório';
    SELECT @EstoqueNotebookAntes = Estoque FROM dbo.Produtos WHERE ProdutoID = @NotebookID;
    SELECT @EstoqueMonitorAntes = Estoque FROM dbo.Produtos WHERE ProdutoID = @MonitorID;
    SELECT @EstoqueCadeiraAntes = Estoque FROM dbo.Produtos WHERE ProdutoID = @CadeiraID;

    UPDATE dbo.Pedidos
    SET StatusPedido = N'Pago'
    WHERE PedidoID IN (@PedidoBrunoID, @PedidoCarlaID);
    SET @LinhasAfetadas = @@ROWCOUNT;

    IF @LinhasAfetadas <> 2
        THROW 51062, 'Teste R4 falhou: a atualizacao em lote nao afetou dois pedidos.', 1;
    IF (SELECT Estoque FROM dbo.Produtos WHERE ProdutoID = @NotebookID) <> @EstoqueNotebookAntes - 1
       OR (SELECT Estoque FROM dbo.Produtos WHERE ProdutoID = @MonitorID) <> @EstoqueMonitorAntes - 1
       OR (SELECT Estoque FROM dbo.Produtos WHERE ProdutoID = @CadeiraID) <> @EstoqueCadeiraAntes - 2
        THROW 51063, 'Teste R4 falhou: o pagamento em lote nao baixou os estoques esperados.', 1;
END;
ELSE IF @StatusBruno <> N'Pago' OR @StatusCarla <> N'Pago'
    THROW 51064, 'Validacao R4: os pedidos do teste em lote estao em estados inesperados.', 1;
ELSE
BEGIN
    DECLARE @EstoqueAntesRepeticao int;
    DECLARE @EstoqueDepoisRepeticao int;
    SELECT @EstoqueAntesRepeticao = SUM(Estoque) FROM dbo.Produtos
    WHERE Nome IN (N'Notebook Pro', N'Monitor 24', N'Cadeira Escritório');
    UPDATE dbo.Pedidos
    SET StatusPedido = N'Pago'
    WHERE PedidoID IN (@PedidoBrunoID, @PedidoCarlaID);
    SELECT @EstoqueDepoisRepeticao = SUM(Estoque) FROM dbo.Produtos
    WHERE Nome IN (N'Notebook Pro', N'Monitor 24', N'Cadeira Escritório');
    IF @EstoqueAntesRepeticao <> @EstoqueDepoisRepeticao
        THROW 51065, 'Teste R4 falhou: a repeticao do pagamento em lote reduziu estoque.', 1;
END;

/* O pedido de teste pede seis headsets, mas o estoque e menor; a mudanca inteira e rejeitada. */
SET @ErroTeste = NULL;
BEGIN TRY
    UPDATE dbo.Pedidos
    SET StatusPedido = N'Pago'
    WHERE PedidoID = @PedidoSemEstoqueID
      AND StatusPedido = N'Pendente';
END TRY
BEGIN CATCH
    SET @ErroTeste = ERROR_NUMBER();
END CATCH;

IF @ErroTeste IS NULL
    THROW 51066, 'Teste R4 falhou: pagamento sem estoque deveria ser rejeitado.', 1;
IF @ErroTeste <> 51050
    THROW 51067, 'Teste R4 falhou: pagamento sem estoque retornou um erro inesperado.', 1;
IF (SELECT StatusPedido FROM dbo.Pedidos WHERE PedidoID = @PedidoSemEstoqueID) <> N'Pendente'
    THROW 51068, 'Teste R4 falhou: o status do pedido sem estoque nao foi revertido.', 1;

PRINT 'Estoques apos o pagamento individual e o pagamento em lote';
SELECT ProdutoID, Nome, Estoque
FROM dbo.Produtos
WHERE ProdutoID IN (@MouseID, @TecladoID, @HeadsetID)
   OR Nome IN (N'Notebook Pro', N'Monitor 24', N'Cadeira Escritório')
ORDER BY Nome;

SELECT p.PedidoID, p.StatusPedido, p.ValorTotal,
       pr.Nome AS Produto, pr.Estoque AS EstoqueAtual,
       SUM(ip.Quantidade) AS QuantidadeSolicitada
FROM dbo.Pedidos AS p
INNER JOIN dbo.ItensPedido AS ip ON ip.PedidoID = p.PedidoID
INNER JOIN dbo.Produtos AS pr ON pr.ProdutoID = ip.ProdutoID
WHERE p.PedidoID = @PedidoSemEstoqueID
GROUP BY p.PedidoID, p.StatusPedido, p.ValorTotal, pr.Nome, pr.Estoque;

/* 4.6 - Desabilitar/reabilitar e confirmar todas as triggers habilitadas. */
DISABLE TRIGGER dbo.trg_AuditarPrecoProduto ON dbo.Produtos;
SELECT name AS TriggerName, is_disabled AS Desabilitada
FROM sys.triggers WHERE name = N'trg_AuditarPrecoProduto';
ENABLE TRIGGER dbo.trg_AuditarPrecoProduto ON dbo.Produtos;

DISABLE TRIGGER dbo.trg_ValidarEstoquePedido ON dbo.Pedidos;
SELECT name AS TriggerName, is_disabled AS Desabilitada
FROM sys.triggers WHERE name = N'trg_ValidarEstoquePedido';
ENABLE TRIGGER dbo.trg_ValidarEstoquePedido ON dbo.Pedidos;

IF EXISTS
(
    SELECT 1 FROM sys.triggers
    WHERE name IN (N'trg_AuditarPrecoProduto', N'trg_ValidarEstoquePedido')
      AND is_disabled = 1
)
    THROW 51069, 'Validacao R4: todas as triggers devem permanecer habilitadas.', 1;

PRINT 'Roteiro 4 executado: auditoria, pagamento em lote e bloqueio de estoque insuficiente validados.';
GO
