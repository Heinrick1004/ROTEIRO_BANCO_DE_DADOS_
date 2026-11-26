/*
    LojaVirtual | Roteiro 5: transacoes e concorrencia
    Execute depois dos Roteiros 0 a 4.
*/
USE [LojaVirtual];
GO
SET NOCOUNT ON;
GO

/* 5.1 - Pagamentos: um pagamento por pedido. */
IF OBJECT_ID(N'dbo.Pagamentos', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Pagamentos
    (
        PagamentoID int IDENTITY(1,1) NOT NULL,
        PedidoID int NOT NULL,
        DataPagamento datetime2(0) NOT NULL
            CONSTRAINT DF_Pagamentos_DataPagamento DEFAULT (SYSUTCDATETIME()),
        ValorPago decimal(12,2) NOT NULL,
        FormaPagamento nvarchar(30) NOT NULL,
        CONSTRAINT PK_Pagamentos PRIMARY KEY CLUSTERED (PagamentoID),
        CONSTRAINT UQ_Pagamentos_PedidoID UNIQUE (PedidoID),
        CONSTRAINT CK_Pagamentos_ValorPago CHECK (ValorPago > 0),
        CONSTRAINT CK_Pagamentos_FormaPagamento CHECK (LEN(LTRIM(RTRIM(FormaPagamento))) > 0),
        CONSTRAINT FK_Pagamentos_Pedidos FOREIGN KEY (PedidoID)
            REFERENCES dbo.Pedidos (PedidoID)
    );
END;
GO

/* 5.2 - Processamento atomico; a trigger de estoque participa desta transacao. */
CREATE OR ALTER PROCEDURE dbo.sp_ProcessarPagamento
    @PedidoID int,
    @FormaPagamento nvarchar(30)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @PedidoID IS NULL OR @PedidoID <= 0
        THROW 51080, 'Informe um PedidoID valido.', 1;

    IF @FormaPagamento IS NULL OR LEN(LTRIM(RTRIM(@FormaPagamento))) = 0
        THROW 51084, 'Informe uma forma de pagamento.', 1;

    IF @@TRANCOUNT <> 0
        THROW 51085, 'A procedure deve ser chamada sem uma transacao externa aberta.', 1;

    DECLARE @StatusPedido nvarchar(20);
    DECLARE @ValorTotal decimal(12,2);
    DECLARE @LinhasAfetadas int;

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @StatusPedido = p.StatusPedido,
               @ValorTotal = p.ValorTotal
        FROM dbo.Pedidos AS p WITH (UPDLOCK, HOLDLOCK)
        WHERE p.PedidoID = @PedidoID;

        IF @StatusPedido IS NULL
            THROW 51081, 'Pedido nao encontrado.', 1;

        IF @StatusPedido <> N'Pendente'
            THROW 51082, 'Somente pedidos Pendentes podem ser pagos.', 1;

        IF @ValorTotal <= 0
            THROW 51086, 'O valor total do pedido precisa ser positivo.', 1;

        INSERT INTO dbo.Pagamentos (PedidoID, DataPagamento, ValorPago, FormaPagamento)
        VALUES (@PedidoID, SYSUTCDATETIME(), @ValorTotal, @FormaPagamento);

        UPDATE dbo.Pedidos
        SET StatusPedido = N'Pago'
        WHERE PedidoID = @PedidoID
          AND StatusPedido = N'Pendente';

        SET @LinhasAfetadas = @@ROWCOUNT;
        IF @LinhasAfetadas <> 1
            THROW 51087, 'O status do pedido mudou durante o processamento do pagamento.', 1;

        /* trg_ValidarEstoquePedido atualiza o estoque dentro desta transacao. */
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

/* 5.3 - Pedidos especificos para validar o pagamento e a concorrencia. */
DECLARE @ClienteDiegoID int;
DECLARE @ProdutoLuminariaID int;
DECLARE @PedidoValidoID int;
DECLARE @PedidoConcorrenciaID int;
DECLARE @PedidoSemEstoqueID int;

SELECT @ClienteDiegoID = ClienteID
FROM dbo.Clientes
WHERE Email = N'diego.alves@lojavirtual.local';

SELECT @ProdutoLuminariaID = ProdutoID
FROM dbo.Produtos
WHERE Nome = N'Luminária de Mesa';

IF @ClienteDiegoID IS NULL OR @ProdutoLuminariaID IS NULL
    THROW 51088, 'Validacao R5: cliente ou produto de demonstracao nao encontrado.', 1;

IF NOT EXISTS
(
    SELECT 1 FROM dbo.Pedidos
    WHERE ClienteID = @ClienteDiegoID
      AND DataPedido = CONVERT(datetime2(0), '2026-05-01T10:00:00', 126)
)
BEGIN
    INSERT INTO dbo.Pedidos (ClienteID, DataPedido, StatusPedido, ValorTotal)
    VALUES
    (
        @ClienteDiegoID,
        CONVERT(datetime2(0), '2026-05-01T10:00:00', 126),
        N'Pendente',
        79.90
    );
END;

SELECT @PedidoValidoID = PedidoID FROM dbo.Pedidos
WHERE ClienteID = @ClienteDiegoID
  AND DataPedido = CONVERT(datetime2(0), '2026-05-01T10:00:00', 126);

IF NOT EXISTS
(
    SELECT 1 FROM dbo.ItensPedido
    WHERE PedidoID = @PedidoValidoID AND ProdutoID = @ProdutoLuminariaID
)
BEGIN
    INSERT INTO dbo.ItensPedido (PedidoID, ProdutoID, Quantidade, PrecoUnitario)
    SELECT @PedidoValidoID, @ProdutoLuminariaID, 1, Preco
    FROM dbo.Produtos
    WHERE ProdutoID = @ProdutoLuminariaID;
END;

IF NOT EXISTS
(
    SELECT 1 FROM dbo.Pedidos
    WHERE ClienteID = @ClienteDiegoID
      AND DataPedido = CONVERT(datetime2(0), '2026-05-02T10:00:00', 126)
)
BEGIN
    INSERT INTO dbo.Pedidos (ClienteID, DataPedido, StatusPedido, ValorTotal)
    VALUES
    (
        @ClienteDiegoID,
        CONVERT(datetime2(0), '2026-05-02T10:00:00', 126),
        N'Pendente',
        79.90
    );
END;

SELECT @PedidoConcorrenciaID = PedidoID FROM dbo.Pedidos
WHERE ClienteID = @ClienteDiegoID
  AND DataPedido = CONVERT(datetime2(0), '2026-05-02T10:00:00', 126);

IF NOT EXISTS
(
    SELECT 1 FROM dbo.ItensPedido
    WHERE PedidoID = @PedidoConcorrenciaID AND ProdutoID = @ProdutoLuminariaID
)
BEGIN
    INSERT INTO dbo.ItensPedido (PedidoID, ProdutoID, Quantidade, PrecoUnitario)
    SELECT @PedidoConcorrenciaID, @ProdutoLuminariaID, 1, Preco
    FROM dbo.Produtos
    WHERE ProdutoID = @ProdutoLuminariaID;
END;

SELECT @PedidoSemEstoqueID = PedidoID
FROM dbo.Pedidos
WHERE ClienteID = @ClienteDiegoID
  AND DataPedido = CONVERT(datetime2(0), '2026-04-01T12:00:00', 126);

IF @PedidoValidoID IS NULL OR @PedidoConcorrenciaID IS NULL OR @PedidoSemEstoqueID IS NULL
    THROW 51089, 'Validacao R5: um dos pedidos de teste nao foi encontrado.', 1;

/* 5.4 - Pagamento valido; a reexecucao reconhece o teste ja processado. */
DECLARE @StatusPedidoTeste nvarchar(20);
DECLARE @EstoqueAntes int;
DECLARE @EstoqueDepois int;
DECLARE @ErroTeste int;

SELECT @StatusPedidoTeste = StatusPedido
FROM dbo.Pedidos
WHERE PedidoID = @PedidoValidoID;

IF NOT EXISTS (SELECT 1 FROM dbo.Pagamentos WHERE PedidoID = @PedidoValidoID)
BEGIN
    IF @StatusPedidoTeste <> N'Pendente'
        THROW 51090, 'Validacao R5: o pedido de pagamento valido nao esta Pendente.', 1;

    SELECT @EstoqueAntes = Estoque
    FROM dbo.Produtos
    WHERE ProdutoID = @ProdutoLuminariaID;

    EXEC dbo.sp_ProcessarPagamento
        @PedidoID = @PedidoValidoID,
        @FormaPagamento = N'PIX';

    SELECT @EstoqueDepois = Estoque
    FROM dbo.Produtos
    WHERE ProdutoID = @ProdutoLuminariaID;

    IF @EstoqueDepois <> @EstoqueAntes - 1
        THROW 51091, 'Teste R5 falhou: pagamento valido nao acionou a reducao de estoque.', 1;
END;
ELSE IF @StatusPedidoTeste <> N'Pago'
    THROW 51092, 'Validacao R5: existe pagamento para um pedido que nao esta Pago.', 1;

SELECT p.PedidoID, p.StatusPedido, p.ValorTotal,
       pg.ValorPago, pg.FormaPagamento, pr.Estoque AS EstoqueAtual
FROM dbo.Pedidos AS p
INNER JOIN dbo.Pagamentos AS pg ON pg.PedidoID = p.PedidoID
INNER JOIN dbo.ItensPedido AS ip ON ip.PedidoID = p.PedidoID
INNER JOIN dbo.Produtos AS pr ON pr.ProdutoID = ip.ProdutoID
WHERE p.PedidoID = @PedidoValidoID;

/* 5.5 - Pedido inexistente: nenhum pagamento parcial pode permanecer. */
SET @ErroTeste = NULL;
BEGIN TRY
    EXEC dbo.sp_ProcessarPagamento @PedidoID = 2147483647, @FormaPagamento = N'PIX';
END TRY
BEGIN CATCH
    SET @ErroTeste = ERROR_NUMBER();
END CATCH;
IF @ErroTeste IS NULL OR @ErroTeste <> 51081
    THROW 51093, 'Teste R5 falhou: pedido inexistente nao retornou o erro esperado.', 1;
IF EXISTS (SELECT 1 FROM dbo.Pagamentos WHERE PedidoID = 2147483647)
    THROW 51094, 'Teste R5 falhou: pagamento de pedido inexistente foi gravado.', 1;
IF @@TRANCOUNT <> 0 OR XACT_STATE() <> 0
    THROW 51095, 'Teste R5 falhou: a transacao nao foi encerrada apos pedido inexistente.', 1;

/* 5.6 - Pedido ja pago: a segunda tentativa e rejeitada sem duplicar pagamento. */
SET @ErroTeste = NULL;
BEGIN TRY
    EXEC dbo.sp_ProcessarPagamento @PedidoID = @PedidoValidoID, @FormaPagamento = N'Cartão';
END TRY
BEGIN CATCH
    SET @ErroTeste = ERROR_NUMBER();
END CATCH;
IF @ErroTeste IS NULL OR @ErroTeste <> 51082
    THROW 51096, 'Teste R5 falhou: pedido ja Pago nao retornou o erro esperado.', 1;
IF (SELECT COUNT(*) FROM dbo.Pagamentos WHERE PedidoID = @PedidoValidoID) <> 1
    THROW 51097, 'Teste R5 falhou: foi gravado pagamento duplicado.', 1;
IF @@TRANCOUNT <> 0 OR XACT_STATE() <> 0
    THROW 51098, 'Teste R5 falhou: a transacao nao foi encerrada apos pedido ja Pago.', 1;

/* 5.7 - Falta de estoque: pagamento/status/baixa devem sofrer rollback juntos. */
DECLARE @HeadsetID int;
DECLARE @EstoqueHeadsetAntes int;
DECLARE @EstoqueHeadsetDepois int;
SELECT @HeadsetID = ProdutoID FROM dbo.Produtos WHERE Nome = N'Headset USB';
SELECT @EstoqueHeadsetAntes = Estoque FROM dbo.Produtos WHERE ProdutoID = @HeadsetID;

SET @ErroTeste = NULL;
BEGIN TRY
    EXEC dbo.sp_ProcessarPagamento @PedidoID = @PedidoSemEstoqueID, @FormaPagamento = N'PIX';
END TRY
BEGIN CATCH
    SET @ErroTeste = ERROR_NUMBER();
END CATCH;

SELECT @EstoqueHeadsetDepois = Estoque
FROM dbo.Produtos
WHERE ProdutoID = @HeadsetID;

IF @ErroTeste IS NULL OR @ErroTeste <> 51050
    THROW 51099, 'Teste R5 falhou: falta de estoque nao retornou o erro esperado da trigger.', 1;
IF (SELECT StatusPedido FROM dbo.Pedidos WHERE PedidoID = @PedidoSemEstoqueID) <> N'Pendente'
   OR EXISTS (SELECT 1 FROM dbo.Pagamentos WHERE PedidoID = @PedidoSemEstoqueID)
   OR @EstoqueHeadsetDepois <> @EstoqueHeadsetAntes
    THROW 51100, 'Teste R5 falhou: pagamento, status e estoque nao foram revertidos juntos.', 1;
IF @@TRANCOUNT <> 0 OR XACT_STATE() <> 0
    THROW 51101, 'Teste R5 falhou: a transacao nao foi encerrada apos falta de estoque.', 1;

SELECT @ErroTeste AS ErroEsperadoFaltaEstoque,
       @EstoqueHeadsetAntes AS EstoqueAntes,
       @EstoqueHeadsetDepois AS EstoqueDepois,
       (SELECT COUNT(*) FROM dbo.Pagamentos WHERE PedidoID = @PedidoSemEstoqueID) AS PagamentosParciais;

IF (SELECT COUNT(*) FROM dbo.Pagamentos WHERE PedidoID = @PedidoValidoID) <> 1
   OR EXISTS
   (
       SELECT 1
       FROM dbo.Pedidos AS p
       INNER JOIN dbo.Pagamentos AS pg ON pg.PedidoID = p.PedidoID
       WHERE p.PedidoID = @PedidoValidoID
         AND (p.StatusPedido <> N'Pago' OR pg.ValorPago <> p.ValorTotal)
   )
    THROW 51102, 'Validacao R5: pagamento, status e valor pago nao estao consistentes.', 1;

/* 5.8 - Pedido reservado para duas sessoes concorrentes, ainda nao processado aqui. */
SELECT @PedidoConcorrenciaID AS PedidoIDParaTesteConcorrente,
       p.StatusPedido, p.ValorTotal
FROM dbo.Pedidos AS p
WHERE p.PedidoID = @PedidoConcorrenciaID;

IF (SELECT StatusPedido FROM dbo.Pedidos WHERE PedidoID = @PedidoConcorrenciaID) = N'Pendente'
    PRINT 'Pedido concorrente permanece Pendente e esta pronto para o teste em duas conexoes.';
ELSE IF (SELECT StatusPedido FROM dbo.Pedidos WHERE PedidoID = @PedidoConcorrenciaID) = N'Pago'
     AND (SELECT COUNT(*) FROM dbo.Pagamentos WHERE PedidoID = @PedidoConcorrenciaID) = 1
    PRINT 'Teste concorrente ja concluido: o pedido possui um unico pagamento.';
ELSE
    THROW 51103, 'Validacao R5: estado inesperado para o pedido concorrente.', 1;

PRINT 'Roteiro 5: transacoes de pagamento validadas; confira @@TRANCOUNT = 0.';
GO

/*
    TESTE MANUAL/DUAS CONEXOES - pagamento concorrente do mesmo pedido
    Rode simultaneamente o mesmo bloco em duas janelas do SSMS (ou duas conexoes sqlcmd).
    O pedido de 02/05/2026 e deliberadamente reservado para esse teste.

    DECLARE @PedidoID int;
    SELECT @PedidoID = p.PedidoID
    FROM dbo.Pedidos AS p
    INNER JOIN dbo.Clientes AS c ON c.ClienteID = p.ClienteID
    WHERE c.Email = N'diego.alves@lojavirtual.local'
      AND p.DataPedido = CONVERT(datetime2(0), '2026-05-02T10:00:00', 126);
    BEGIN TRY
        EXEC dbo.sp_ProcessarPagamento @PedidoID = @PedidoID, @FormaPagamento = N'PIX';
        PRINT 'Pagamento concorrente concluido nesta sessao.';
    END TRY
    BEGIN CATCH
        SELECT ERROR_NUMBER() AS ErroConcorrenteEsperado,
               ERROR_MESSAGE() AS MensagemConcorrente;
    END CATCH;
    SELECT @@TRANCOUNT AS TransacoesAbertasNestaSessao;

    Ao final, confira uma linha em dbo.Pagamentos, status Pago e apenas uma baixa no estoque.

    TESTE DE BLOQUEIO E ISOLAMENTO (produto Luminaria de Mesa)
    Sessao A, primeiro READ COMMITTED, depois SERIALIZABLE:
      SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
      BEGIN TRANSACTION;
      SELECT Estoque FROM dbo.Produtos WHERE Nome = N'Luminária de Mesa';
      WAITFOR DELAY '00:00:06';
      COMMIT TRANSACTION;
    Sessao B durante o WAITFOR:
      BEGIN TRANSACTION;
      UPDATE dbo.Produtos SET Estoque = Estoque + 1 WHERE Nome = N'Luminária de Mesa';
      ROLLBACK TRANSACTION;
    Compare o tempo de espera da Sessao B em READ COMMITTED e SERIALIZABLE.
    Termine sempre com as duas sessoes sem transacao aberta.
*/
