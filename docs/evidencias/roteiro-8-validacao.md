# Validação do Roteiro 8

Executado em 26/11/2026 no banco `LojaVirtual`.

- `vw_CatalogoPublico` expôs ProdutoID, Nome, Preco e Disponibilidade, sem coluna de estoque.
- `usr_CatalogoTeste` foi criado sem login e associado a `rl_CatalogoLeitura`.
- No contexto desse usuário: SELECT na view = permitido; SELECT em `dbo.Produtos` = negado (erro 229); EXECUTE na busca = permitido; EXECUTE em `sp_AtualizarPrecoProduto` e `sp_ProcessarPagamento` = negado.
- A busca por `Cabo` retornou Cabo HDMI como `Indisponível`. Um termo sem correspondência e um termo com apóstrofo retornaram zero linhas sem erro de sintaxe.
- O contexto de segurança foi revertido após os testes normais e após um erro controlado capturado no `CATCH`.
- Query Store estava `READ_WRITE`, com captura `AUTO`; as consultas às tabelas de Query Store selecionaram IDs, tamanhos e métricas, sem registrar o texto SQL.
- O teste de monitoramento em duas conexões SQLCMD observa somente o ID explícito de uma sessão de teste e retorna métricas sem login, host ou texto SQL; as saídas reais estão em `roteiro-8-monitoramento-sessao-A.log` e `roteiro-8-monitoramento-sqlcmd-B.log`.
- A procedure `sp_AtualizarPrecoProduto` foi revisada; o papel de catálogo não pode executá-la nem processar pagamentos.

O ambiente não tinha SSMS instalado, portanto não há capturas de interface. Esta evidência é um resumo dos resultados reais do SQLCMD.
