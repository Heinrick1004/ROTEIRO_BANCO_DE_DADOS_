/*
    LojaVirtual | Roteiro 8: seguranca e monitoramento
    Execute depois dos Roteiros 0 a 7.
    O resultado da consulta de monitoramento mostra somente a sessao atual;
    nao exporte login_name/host_name para o relatorio.
*/
USE [LojaVirtual];
GO
SET NOCOUNT ON;
GO

/* 8.1 - View publica sem a quantidade exata do estoque. */
CREATE OR ALTER VIEW dbo.vw_CatalogoPublico
AS
    SELECT p.ProdutoID,
           p.Nome,
           p.Preco,
           CASE
               WHEN p.Ativo = 1 AND p.Estoque > 0 THEN N'Disponível'
               ELSE N'Indisponível'
           END AS Disponibilidade
    FROM dbo.Produtos AS p
    WHERE p.Ativo = 1;
GO

/* 8.2 - Busca dinamica parametrizada. EXECUTE AS OWNER permite a procedure
   consultar Produtos sem conceder SELECT direto ao papel de catalogo. */
CREATE OR ALTER PROCEDURE dbo.sp_BuscarProdutoSeguro
    @Termo nvarchar(150)
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;

    IF @Termo IS NULL OR LEN(LTRIM(RTRIM(@Termo))) = 0
        THROW 51140, 'Informe um termo de busca nao vazio.', 1;

    DECLARE @Comando nvarchar(max) = N'
        SELECT p.ProdutoID,
               p.Nome,
               p.Preco,
               CASE
                   WHEN p.Ativo = 1 AND p.Estoque > 0 THEN N''Disponível''
                   ELSE N''Indisponível''
               END AS Disponibilidade
        FROM dbo.Produtos AS p
        WHERE p.Ativo = 1
          AND p.Nome LIKE N''%'' + @Termo + N''%''
        ORDER BY p.Nome;';

    EXEC sys.sp_executesql
        @Comando,
        N'@Termo nvarchar(150)',
        @Termo = @Termo;
END;
GO

/* 8.3 - Role, usuario contido sem login e privilégio minimo. */
IF DATABASE_PRINCIPAL_ID(N'rl_CatalogoLeitura') IS NULL
    CREATE ROLE rl_CatalogoLeitura AUTHORIZATION dbo;
GO

IF DATABASE_PRINCIPAL_ID(N'usr_CatalogoTeste') IS NULL
    CREATE USER usr_CatalogoTeste WITHOUT LOGIN WITH DEFAULT_SCHEMA = dbo;
GO

IF NOT EXISTS
(
    SELECT 1
    FROM sys.database_role_members AS drm
    INNER JOIN sys.database_principals AS r
        ON r.principal_id = drm.role_principal_id
    INNER JOIN sys.database_principals AS u
        ON u.principal_id = drm.member_principal_id
    WHERE r.name = N'rl_CatalogoLeitura'
      AND u.name = N'usr_CatalogoTeste'
)
    ALTER ROLE rl_CatalogoLeitura ADD MEMBER usr_CatalogoTeste;
GO

GRANT SELECT ON OBJECT::dbo.vw_CatalogoPublico TO rl_CatalogoLeitura;
GRANT EXECUTE ON OBJECT::dbo.sp_BuscarProdutoSeguro TO rl_CatalogoLeitura;
DENY SELECT ON OBJECT::dbo.Produtos TO rl_CatalogoLeitura;
GO

/* 8.4 - Testes no contexto do usuario, com REVERT garantido pelo CATCH. */
DECLARE @ContextoTesteAtivo bit = 0;
DECLARE @ErroAcessoDireto int;
DECLARE @PermissaoView int;
DECLARE @PermissaoTabela int;
DECLARE @PermissaoBusca int;
DECLARE @PermissaoAtualizacao int;
DECLARE @PermissaoPagamento int;

BEGIN TRY
    EXECUTE AS USER = N'usr_CatalogoTeste';
    SET @ContextoTesteAtivo = 1;

    PRINT 'Catalogo publico no contexto de usr_CatalogoTeste';
    SELECT ProdutoID, Nome, Preco, Disponibilidade
    FROM dbo.vw_CatalogoPublico
    ORDER BY Nome;

    PRINT 'Busca parametrizada comum';
    EXEC dbo.sp_BuscarProdutoSeguro @Termo = N'Cabo';

    PRINT 'Busca por produto inexistente (resultado vazio)';
    EXEC dbo.sp_BuscarProdutoSeguro @Termo = N'Produto Inexistente';

    PRINT 'Busca com apostrofo literal (resultado vazio, sem erro de sintaxe)';
    EXEC dbo.sp_BuscarProdutoSeguro @Termo = N'Cabo d''Água';

    SET @ErroAcessoDireto = NULL;
    BEGIN TRY
        SELECT ProdutoID, Nome, Preco, Estoque
        FROM dbo.Produtos;
    END TRY
    BEGIN CATCH
        SET @ErroAcessoDireto = ERROR_NUMBER();
    END CATCH;

    IF @ErroAcessoDireto IS NULL OR @ErroAcessoDireto <> 229
        THROW 51141, 'Teste R8 falhou: acesso direto a dbo.Produtos deveria ser negado.', 1;

    SET @PermissaoView = HAS_PERMS_BY_NAME(N'dbo.vw_CatalogoPublico', N'OBJECT', N'SELECT');
    SET @PermissaoTabela = HAS_PERMS_BY_NAME(N'dbo.Produtos', N'OBJECT', N'SELECT');
    SET @PermissaoBusca = HAS_PERMS_BY_NAME(N'dbo.sp_BuscarProdutoSeguro', N'OBJECT', N'EXECUTE');
    SET @PermissaoAtualizacao = HAS_PERMS_BY_NAME(N'dbo.sp_AtualizarPrecoProduto', N'OBJECT', N'EXECUTE');
    SET @PermissaoPagamento = HAS_PERMS_BY_NAME(N'dbo.sp_ProcessarPagamento', N'OBJECT', N'EXECUTE');

    SELECT @PermissaoView AS PodeLerView,
           @PermissaoTabela AS PodeLerTabelaProdutos,
           @PermissaoBusca AS PodeExecutarBusca,
           @PermissaoAtualizacao AS PodeAtualizarPreco,
           @PermissaoPagamento AS PodeProcessarPagamento,
           @ErroAcessoDireto AS ErroAcessoDireto;

    IF @PermissaoView <> 1 OR @PermissaoTabela <> 0 OR @PermissaoBusca <> 1
       OR @PermissaoAtualizacao <> 0 OR @PermissaoPagamento <> 0
        THROW 51142, 'Validacao R8: as permissoes do papel nao respeitam o menor privilegio.', 1;

    REVERT;
    SET @ContextoTesteAtivo = 0;
END TRY
BEGIN CATCH
    IF @ContextoTesteAtivo = 1
        REVERT;
    THROW;
END CATCH;

PRINT 'Contexto de seguranca revertido apos os testes.';

/* Forca um erro de teste depois de EXECUTE AS para confirmar a reversao no CATCH. */
DECLARE @ContextoErroAtivo bit = 0;
DECLARE @ErroControlado int;

BEGIN TRY
    EXECUTE AS USER = N'usr_CatalogoTeste';
    SET @ContextoErroAtivo = 1;
    THROW 51144, 'Erro controlado para validar REVERT no CATCH.', 1;
END TRY
BEGIN CATCH
    SET @ErroControlado = ERROR_NUMBER();
    IF @ContextoErroAtivo = 1
        REVERT;
    SET @ContextoErroAtivo = 0;
END CATCH;

IF @ErroControlado <> 51144 OR @ContextoErroAtivo <> 0
   OR USER_NAME() = N'usr_CatalogoTeste'
    THROW 51145, 'Validacao R8: o contexto nao foi revertido depois do erro controlado.', 1;

PRINT 'Teste de erro controlado confirmou REVERT no CATCH.';

/* A view nao deve expor uma coluna de estoque ou permitir contagem exata. */
IF EXISTS
(
    SELECT 1
    FROM sys.columns AS c
    WHERE c.object_id = OBJECT_ID(N'dbo.vw_CatalogoPublico')
      AND c.name IN (N'Estoque', N'Ativo')
)
    THROW 51143, 'Validacao R8: a view publica expoe uma coluna interna.', 1;

/* 8.5 - Monitoramento restrito a esta sessao; nao inclui outras pessoas. */
SELECT r.session_id,
       s.login_name,
       s.host_name,
       DB_NAME(r.database_id) AS Banco,
       r.status,
       r.command,
       r.cpu_time,
       r.total_elapsed_time,
       r.wait_type
FROM sys.dm_exec_requests AS r
INNER JOIN sys.dm_exec_sessions AS s
    ON s.session_id = r.session_id
WHERE r.session_id = @@SPID
  AND s.is_user_process = 1;

/* 8.6 - Query Store: consulta apenas estado, IDs e contagens; nao imprime SQL-text. */
DECLARE @EstadoQueryStore nvarchar(60);

BEGIN TRY
    SELECT @EstadoQueryStore = actual_state_desc
    FROM sys.database_query_store_options;

    SELECT actual_state_desc, desired_state_desc,
           readonly_reason, query_capture_mode_desc,
           current_storage_size_mb, max_storage_size_mb
    FROM sys.database_query_store_options;

    IF @EstadoQueryStore IN (N'READ_WRITE', N'READ_ONLY')
    BEGIN
        SELECT TOP (10)
               q.query_id,
               qt.query_text_id,
               DATALENGTH(qt.query_sql_text) AS QueryTextBytes,
               COUNT(DISTINCT pl.plan_id) AS QuantidadePlanos,
               SUM(rs.count_executions) AS TotalExecucoes,
               CONVERT(decimal(18,2), AVG(rs.avg_duration)) AS DuracaoMediaMicrosegundos
        FROM sys.query_store_query AS q
        INNER JOIN sys.query_store_query_text AS qt
            ON qt.query_text_id = q.query_text_id
        LEFT JOIN sys.query_store_plan AS pl
            ON pl.query_id = q.query_id
        LEFT JOIN sys.query_store_runtime_stats AS rs
            ON rs.plan_id = pl.plan_id
        GROUP BY q.query_id, qt.query_text_id, DATALENGTH(qt.query_sql_text)
        ORDER BY q.query_id DESC;
    END;
    ELSE
        PRINT 'Query Store desabilitado; nenhuma tentativa de habilitacao foi feita.';
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS ErroQueryStore,
           ERROR_MESSAGE() AS MensagemQueryStore;
    PRINT 'Acesso ao Query Store falhou ou esta indisponivel; nenhuma permissao foi contornada.';
END CATCH;

/* 8.7 - Revisao da procedure de atualizacao criada no Roteiro 3. */
SELECT OBJECT_SCHEMA_NAME(p.object_id) AS SchemaProcedure,
       p.name AS ProcedureName,
       prm.name AS Parametro,
       TYPE_NAME(prm.user_type_id) AS Tipo,
       prm.max_length AS TamanhoBytes,
       CASE WHEN OBJECT_DEFINITION(p.object_id) IS NULL THEN N'Indisponivel'
            ELSE N'Definicao disponivel para revisao' END AS Definicao
FROM sys.procedures AS p
LEFT JOIN sys.parameters AS prm
    ON prm.object_id = p.object_id
WHERE p.name = N'sp_AtualizarPrecoProduto'
ORDER BY prm.parameter_id;

PRINT 'Checklist: dbo e colunas-alvo explicitas; tipos de parametros compativeis; sem credenciais; validacoes com THROW; uma atualizacao atomica sem transacao multiparte; nome e comentarios claros; papel de catalogo sem permissao de executar esta procedure.';
PRINT 'Roteiro 8 executado; view, papel, usuario sem login, busca segura e permissoes conferidos.';
GO
