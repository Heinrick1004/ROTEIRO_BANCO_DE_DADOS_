/*
    LojaVirtual | Roteiro 8: sessao controlada para demonstrar monitoramento.
    Execute em uma conexao SQLCMD; consulte o ID retornado na segunda conexao.
    Esta sessao nao altera dados e aguarda 60 segundos para permitir a observacao.
*/
USE [LojaVirtual];
GO
SET NOCOUNT ON;

SELECT @@SPID AS SessaoAlvo,
       DB_NAME() AS Banco,
       N'WAITFOR iniciado; execute 08-monitor-sessao.sql em outra conexao.' AS Etapa;

WAITFOR DELAY '00:01:00';

SELECT @@SPID AS SessaoAlvo,
       @@TRANCOUNT AS TransacoesAbertas,
       N'WAITFOR concluido; nenhuma alteracao de dados foi realizada.' AS Etapa;
GO
