/*
    LojaVirtual | Roteiro 6: cursores e estruturas T-SQL
    Execute depois dos Roteiros 0 a 5.
*/
USE [LojaVirtual];
GO
SET NOCOUNT ON;
GO

/* 6.1 - Alertas de estoque. */
IF OBJECT_ID(N'dbo.AlertasEstoque', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.AlertasEstoque
    (
        AlertaID int IDENTITY(1,1) NOT NULL,
        ProdutoID int NOT NULL,
        DataAlerta datetime2(0) NOT NULL
            CONSTRAINT DF_AlertasEstoque_DataAlerta DEFAULT (SYSUTCDATETIME()),
        NivelAlerta nvarchar(10) NOT NULL,
        Mensagem nvarchar(250) NOT NULL,
        CONSTRAINT PK_AlertasEstoque PRIMARY KEY CLUSTERED (AlertaID),
        CONSTRAINT UQ_AlertasEstoque_Produto_Nivel UNIQUE (ProdutoID, NivelAlerta),
        CONSTRAINT CK_AlertasEstoque_Nivel CHECK (NivelAlerta IN (N'URGENTE', N'ATENCAO')),
        CONSTRAINT FK_AlertasEstoque_Produtos FOREIGN KEY (ProdutoID)
            REFERENCES dbo.Produtos (ProdutoID)
    );
END;
GO

/* 6.2 - Um produto zerado complementa a amostra sem alterar estoque existente. */
IF NOT EXISTS (SELECT 1 FROM dbo.Produtos WHERE Nome = N'Cabo HDMI')
BEGIN
    INSERT INTO dbo.Produtos (CategoriaID, Nome, Preco, Estoque, Ativo)
    SELECT c.CategoriaID, N'Cabo HDMI', 29.90, 0, 1
    FROM dbo.Categorias AS c
    WHERE c.Nome = N'Acessórios';
END;

DECLARE @PagamentosAntes bigint = (SELECT COUNT_BIG(*) FROM dbo.Pagamentos);
DECLARE @EstoqueAntes TABLE
(
    ProdutoID int NOT NULL PRIMARY KEY,
    Estoque int NOT NULL
);

INSERT INTO @EstoqueAntes (ProdutoID, Estoque)
SELECT ProdutoID, Estoque
FROM dbo.Produtos;

/* 6.3 - Cursor LOCAL FAST_FORWARD; os resultados vao para uma tabela de trabalho. */
DECLARE @AlertasCursor TABLE
(
    ProdutoID int NOT NULL PRIMARY KEY,
    NivelAlerta nvarchar(10) NOT NULL,
    Mensagem nvarchar(250) NOT NULL
);

DECLARE @ProdutoID int;
DECLARE @QuantidadeEstoque int;
DECLARE @NivelAlerta nvarchar(10);
DECLARE @Mensagem nvarchar(250);
DECLARE @InicioCursor datetime2(3) = SYSUTCDATETIME();
DECLARE @DuracaoCursorMS int;

SET STATISTICS TIME ON;

BEGIN TRY
    DECLARE cur_Estoque CURSOR LOCAL FAST_FORWARD FOR
        SELECT ProdutoID, Estoque
        FROM dbo.Produtos
        WHERE Estoque <= 5
        ORDER BY ProdutoID;

    OPEN cur_Estoque;
    FETCH NEXT FROM cur_Estoque INTO @ProdutoID, @QuantidadeEstoque;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @NivelAlerta = CASE
                               WHEN @QuantidadeEstoque = 0 THEN N'URGENTE'
                               ELSE N'ATENCAO'
                           END;
        SET @Mensagem = CASE
                            WHEN @QuantidadeEstoque = 0 THEN N'Produto sem unidades em estoque.'
                            ELSE CONCAT(N'Estoque baixo: ', @QuantidadeEstoque, N' unidade(s).')
                        END;

        INSERT INTO @AlertasCursor (ProdutoID, NivelAlerta, Mensagem)
        VALUES (@ProdutoID, @NivelAlerta, @Mensagem);

        FETCH NEXT FROM cur_Estoque INTO @ProdutoID, @QuantidadeEstoque;
    END;

    IF CURSOR_STATUS('local', 'cur_Estoque') >= 0
        CLOSE cur_Estoque;
    IF CURSOR_STATUS('local', 'cur_Estoque') >= -1
        DEALLOCATE cur_Estoque;
END TRY
BEGIN CATCH
    IF CURSOR_STATUS('local', 'cur_Estoque') >= 0
        CLOSE cur_Estoque;
    IF CURSOR_STATUS('local', 'cur_Estoque') >= -1
        DEALLOCATE cur_Estoque;
    SET STATISTICS TIME OFF;
    THROW;
END CATCH;

IF CURSOR_STATUS('local', 'cur_Estoque') <> -3
    THROW 51125, 'Validacao R6: o cursor nao foi desalocado apos a execucao normal.', 1;

PRINT 'Execucao normal: CURSOR_STATUS confirmou o cursor desalocado.';

SET @DuracaoCursorMS = DATEDIFF(millisecond, @InicioCursor, SYSUTCDATETIME());

PRINT 'Resultado produzido pelo cursor';
SELECT ac.ProdutoID, p.Nome AS Produto, p.Estoque,
       ac.NivelAlerta, ac.Mensagem
FROM @AlertasCursor AS ac
INNER JOIN dbo.Produtos AS p ON p.ProdutoID = ac.ProdutoID
ORDER BY ac.ProdutoID;

/* 6.4 - Exercita o CATCH do cursor e comprova CLOSE/DEALLOCATE apos erro. */
DECLARE @ValorCursorErro int;
DECLARE @ErroCursorTeste int = NULL;

BEGIN TRY
    DECLARE cur_EstoqueErro CURSOR LOCAL FAST_FORWARD FOR
        SELECT 1;

    OPEN cur_EstoqueErro;
    FETCH NEXT FROM cur_EstoqueErro INTO @ValorCursorErro;
    THROW 51123, 'Erro controlado para testar a liberacao do cursor.', 1;
END TRY
BEGIN CATCH
    SET @ErroCursorTeste = ERROR_NUMBER();

    IF CURSOR_STATUS('local', 'cur_EstoqueErro') >= 0
        CLOSE cur_EstoqueErro;
    IF CURSOR_STATUS('local', 'cur_EstoqueErro') > -3
        DEALLOCATE cur_EstoqueErro;
END CATCH;

IF @ErroCursorTeste <> 51123
   OR CURSOR_STATUS('local', 'cur_EstoqueErro') <> -3
    THROW 51124, 'Validacao R6: o cursor nao foi liberado apos o erro controlado.', 1;

PRINT 'Erro controlado capturado; CURSOR_STATUS confirmou o cursor desalocado.';

/* 6.5 - A mesma classificacao em operacao orientada a conjuntos. */
DECLARE @AlertasConjunto TABLE
(
    ProdutoID int NOT NULL PRIMARY KEY,
    NivelAlerta nvarchar(10) NOT NULL,
    Mensagem nvarchar(250) NOT NULL
);

DECLARE @InicioSetBased datetime2(3) = SYSUTCDATETIME();
DECLARE @DuracaoSetBasedMS int;

INSERT INTO @AlertasConjunto (ProdutoID, NivelAlerta, Mensagem)
SELECT p.ProdutoID,
       CASE WHEN p.Estoque = 0 THEN N'URGENTE' ELSE N'ATENCAO' END,
       CASE
           WHEN p.Estoque = 0 THEN N'Produto sem unidades em estoque.'
           ELSE CONCAT(N'Estoque baixo: ', p.Estoque, N' unidade(s).')
       END
FROM dbo.Produtos AS p
WHERE p.Estoque <= 5;

SET @DuracaoSetBasedMS = DATEDIFF(millisecond, @InicioSetBased, SYSUTCDATETIME());

PRINT 'Resultado produzido por INSERT INTO SELECT';
SELECT a.ProdutoID, p.Nome AS Produto, p.Estoque,
       a.NivelAlerta, a.Mensagem
FROM @AlertasConjunto AS a
INNER JOIN dbo.Produtos AS p ON p.ProdutoID = a.ProdutoID
ORDER BY a.ProdutoID;

IF EXISTS
(
    SELECT ProdutoID, NivelAlerta, Mensagem FROM @AlertasCursor
    EXCEPT
    SELECT ProdutoID, NivelAlerta, Mensagem FROM @AlertasConjunto
)
OR EXISTS
(
    SELECT ProdutoID, NivelAlerta, Mensagem FROM @AlertasConjunto
    EXCEPT
    SELECT ProdutoID, NivelAlerta, Mensagem FROM @AlertasCursor
)
    THROW 51120, 'Validacao R6: cursor e solucao set-based produziram resultados diferentes.', 1;

SELECT N'Cursor' AS Abordagem,
       6 AS InstrucoesDeControle,
       @DuracaoCursorMS AS DuracaoMS,
       COUNT(*) AS AlertasProduzidos
FROM @AlertasCursor
UNION ALL
SELECT N'Set-based', 1, @DuracaoSetBasedMS, COUNT(*)
FROM @AlertasConjunto;

/* A tabela permanente guarda um alerta por produto e nivel, sem duplicar na reexecucao. */
INSERT INTO dbo.AlertasEstoque (ProdutoID, NivelAlerta, Mensagem)
SELECT ac.ProdutoID, ac.NivelAlerta, ac.Mensagem
FROM @AlertasCursor AS ac
WHERE NOT EXISTS
(
    SELECT 1
    FROM dbo.AlertasEstoque AS ae
    WHERE ae.ProdutoID = ac.ProdutoID
      AND ae.NivelAlerta = ac.NivelAlerta
);

SET STATISTICS TIME OFF;

/* 6.6 - Contagem didatica com variaveis, IF/ELSE, WHILE, CONTINUE e BREAK. */
DECLARE @TotalAlertas int = (SELECT COUNT(*) FROM dbo.AlertasEstoque);
DECLARE @IndiceAlerta int = 1;
DECLARE @Urgentes int = 0;
DECLARE @Atencao int = 0;
DECLARE @NivelAtual nvarchar(10);

WHILE @IndiceAlerta <= @TotalAlertas
BEGIN
    SELECT @NivelAtual = linhas.NivelAlerta
    FROM
    (
        SELECT NivelAlerta,
               ROW_NUMBER() OVER (ORDER BY AlertaID) AS NumeroLinha
        FROM dbo.AlertasEstoque
    ) AS linhas
    WHERE linhas.NumeroLinha = @IndiceAlerta;

    IF @NivelAtual = N'URGENTE'
    BEGIN
        SET @Urgentes = @Urgentes + 1;
        SET @IndiceAlerta = @IndiceAlerta + 1;
        CONTINUE;
    END
    ELSE IF @NivelAtual = N'ATENCAO'
        SET @Atencao = @Atencao + 1;

    SET @IndiceAlerta = @IndiceAlerta + 1;
    IF @IndiceAlerta > @TotalAlertas
        BREAK;
END;

IF @TotalAlertas = 0
    PRINT 'Nao ha alertas de estoque registrados.';
ELSE
BEGIN
    PRINT CONCAT('Alertas URGENTE: ', @Urgentes, '; alertas ATENCAO: ', @Atencao, '.');
END;

/* 6.7 - Garantir que o desafio nao alterou estoque nem pagamentos. */
IF EXISTS
(
    SELECT 1
    FROM dbo.Produtos AS p
    INNER JOIN @EstoqueAntes AS ea ON ea.ProdutoID = p.ProdutoID
    WHERE p.Estoque <> ea.Estoque
)
    THROW 51121, 'Validacao R6: o desafio alterou o estoque de um produto.', 1;

IF (SELECT COUNT_BIG(*) FROM dbo.Pagamentos) <> @PagamentosAntes
    THROW 51122, 'Validacao R6: o desafio alterou registros de pagamento.', 1;

SELECT ae.AlertaID, p.Nome AS Produto, p.Estoque,
       ae.NivelAlerta, ae.DataAlerta, ae.Mensagem
FROM dbo.AlertasEstoque AS ae
INNER JOIN dbo.Produtos AS p ON p.ProdutoID = ae.ProdutoID
ORDER BY ae.NivelAlerta, p.Nome;

PRINT 'Roteiro 6 executado; cursor e operacao set-based conferidos.';
GO
