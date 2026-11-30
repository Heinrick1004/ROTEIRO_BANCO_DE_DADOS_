# LojaVirtual — Loja Virtual ADS

Projeto acadêmico da disciplina Programação de Banco de Dados (UNIP), desenvolvido progressivamente em T-SQL para Microsoft SQL Server.

## Objetivo

Modelar e evoluir o banco de uma loja virtual fictícia, cobrindo clientes, categorias, produtos, pedidos e itens, e posteriormente automação, transações, desempenho, segurança e monitoramento.

## Tecnologias

- Microsoft SQL Server 2022 ou compatível mais recente;
- T-SQL e SQLCMD;
- Git, quando disponível.

## Banco e relacionamentos

O banco chama-se `LojaVirtual`. A primeira etapa cria cinco tabelas principais: `Clientes`, `Categorias`, `Produtos`, `Pedidos` e `ItensPedido`. Produtos pertencem a categorias; pedidos pertencem a clientes; itens ligam pedidos e produtos. `ItensPedido.PrecoUnitario` guarda o preço histórico da venda.

Consulte [estrutura-banco.md](docs/estrutura-banco.md) para campos e chaves.

## Roteiros e validação

Os oito roteiros foram desenvolvidos, executados e validados progressivamente no SQL Server.

| Roteiro | Arquivo | Escopo | Situação |
| --- | --- | --- | --- |
| 0 | `database/00-verificacao-ambiente.sql` | Versão e edição do SQL Server | Executado e validado |
| 1 | `database/01-criacao-e-manipulacao.sql` | Banco, tabelas, dados, consultas e DML controlado | Executado e validado |
| 2 | `database/02-consultas-e-analises.sql` | Consultas e síntese gerencial | Executado e validado |
| 3 | `database/03-views-functions-procedures.sql` | Views, funções e procedures | Executado e validado |
| 4 | `database/04-triggers-e-auditoria.sql` | Triggers, auditoria e regras de estoque | Executado e validado |
| 5 | `database/05-transacoes-e-concorrencia.sql` | Pagamentos, transações e concorrência | Executado e validado |
| 6 | `database/06-cursores-e-estruturas-tsql.sql` | Cursores e estruturas de controle T-SQL | Executado e validado |
| 7 | `database/07-indices-e-performance.sql` | Índices e análise de desempenho | Executado e validado |
| 8 | `database/08-seguranca-e-monitoramento.sql` | Permissões, busca parametrizada e monitoramento | Executado e validado |

### Validação registrada do Roteiro 1

Em 26/11/2026, a instância reportou SQL Server 17.0.1155.3 (versão principal 17, Enterprise Evaluation 64-bit). O banco `LojaVirtual` foi criado e o Roteiro 1 executou sem erros. A conferência encontrou 3 clientes, 3 categorias, 8 produtos, 3 pedidos e 5 itens. A reexecução preservou as contagens e não repetiu as quatro atualizações demonstrativas. Foram conferidas 5 PKs, 3 restrições UNIQUE, 7 CHECKs e 4 FKs habilitadas/confiáveis; `DBCC CHECKCONSTRAINTS` não reportou violações. O item do teclado preservou o preço de venda de R$ 179,00 embora o preço atual seja R$ 189,00.

As saídas reais do SQLCMD estão em `docs/evidencias/`, junto da conferência final somente de leitura. O ambiente não tinha SSMS instalado; por isso, não há capturas de interface.

O Roteiro 2 também foi executado. Foi acrescentado Diego Alves sem pedido; a consulta gerencial confirmou Bruno Lima como maior total (R$ 4.499,00), empate entre Informática e Acessórios com três produtos e uma pessoa sem compras. Os dados de reposição ativos foram Headset USB (4), Cadeira Escritório (6) e Monitor 24 (8).

O Roteiro 3 criou e testou três views, duas funções e duas procedures. Os testes cobriram cliente com e sem pedidos, status existente e NULL, identificadores inexistentes e preço inválido. A procedure atualizou Mouse Wireless para R$ 95,00 e a view confirmou o valor.

O Roteiro 4 criou `AuditoriaPrecos` e as triggers de auditoria e estoque. A execução em lote dos dois pedidos reduziu Mouse Wireless para 28, Teclado Mecânico para 14, Notebook Pro para 9, Monitor 24 para 7 e Cadeira Escritório para 4. O pedido de falta de estoque continua Pendente; as triggers ficaram habilitadas.

O Roteiro 5 criou `Pagamentos` e `sp_ProcessarPagamento`. O teste concorrente em duas conexões SQLCMD produziu exatamente um pagamento e uma baixa para o mesmo pedido; a tentativa perdedora recebeu o erro esperado. No teste de isolamento, a Sessão B levou 4 ms em READ COMMITTED e 4.410 ms em SERIALIZABLE. O ambiente não tinha SSMS instalado. Os blocos para reprodução estão documentados nos scripts.

O Roteiro 6 criou `AlertasEstoque` e gerou três alertas: um URGENTE e dois ATENCAO. Cursor e operação set based retornaram o mesmo resultado; o tempo medido foi 0 ms para o cursor e 1 ms para a operação set based em uma amostra de três produtos. O desafio confirmou que não alterou estoque nem pagamentos.

O Roteiro 7 criou `IX_Pedidos_Cliente_Data` com as colunas-chave e incluídas exigidas. O plano passou de Clustered Index Scan para Index Seek; as leituras lógicas foram 2 antes e depois, com 0 ms reportados nesta amostra de seis pedidos. YEAR e intervalo retornaram as mesmas seis linhas. O índice sugerido para `ItensPedido` permaneceu sem criação.

O Roteiro 8 criou a view pública, a role e o usuário sem login. No contexto de teste, a view e a busca foram permitidas; o acesso direto a `Produtos` foi negado com erro 229; atualização de preço e processamento de pagamento ficaram sem permissão. O contexto foi revertido após o fluxo normal e após um erro controlado. Query Store estava READ_WRITE. O monitoramento foi reproduzido em duas conexões SQLCMD, observando um ID de teste e registrando métricas sem login, host ou texto SQL.

## Ordem de execução

Execute os arquivos pela SQLCMD em ordem numérica e confira cada saída antes de passar ao próximo. O guia inclui exemplos de comandos e opções para preservar as mensagens de erro.

O script do Roteiro 1 não remove banco, tabelas ou dados existentes. A operação `DELETE` fica restrita ao cliente de teste criado pelo próprio roteiro e confirma a quantidade removida por `@@ROWCOUNT`.

Consulte [guia-execucao.md](docs/guia-execucao.md) para detalhes. Capturas reais podem ser guardadas em [docs/evidencias](docs/evidencias/).
