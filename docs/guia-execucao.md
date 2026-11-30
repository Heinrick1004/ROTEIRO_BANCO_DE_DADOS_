# Guia de execução

## Pré-requisitos

- SQL Server 2022 (versão principal 16) ou compatível mais recente;
- SQLCMD conectado à instância pretendida;
- Permissão para consultar o servidor e criar o banco `LojaVirtual`.

## Execução com SQLCMD

Execute os comandos abaixo no PowerShell a partir da raiz do projeto, substituindo `<instancia>` pelo nome da instância. A opção `-b` devolve código de saída diferente de zero quando há erro; `-o` grava a saída real no arquivo indicado; `-f 65001` usa UTF-8. Os exemplos incluem `-C` para a instância local de laboratório auditada, cujo certificado não era confiável no cliente; em uma instância remota, use certificado confiável e retire essa opção.

```powershell
sqlcmd -S "<instancia>" -C -f 65001 -E -d master -b -i database/00-verificacao-ambiente.sql -o docs/evidencias/roteiro-0-verificacao.log
sqlcmd -S "<instancia>" -C -f 65001 -E -d master -b -i database/01-criacao-e-manipulacao.sql -o docs/evidencias/roteiro-1-execucao.log
sqlcmd -S "<instancia>" -C -f 65001 -E -d LojaVirtual -b -i database/02-consultas-e-analises.sql -o docs/evidencias/roteiro-2-execucao.log
sqlcmd -S "<instancia>" -C -f 65001 -E -d LojaVirtual -b -i database/03-views-functions-procedures.sql -o docs/evidencias/roteiro-3-execucao.log
sqlcmd -S "<instancia>" -C -f 65001 -E -d LojaVirtual -b -i database/04-triggers-e-auditoria.sql -o docs/evidencias/roteiro-4-execucao.log
sqlcmd -S "<instancia>" -C -f 65001 -E -d LojaVirtual -b -i database/05-transacoes-e-concorrencia.sql -o docs/evidencias/roteiro-5-execucao.log
sqlcmd -S "<instancia>" -C -f 65001 -E -d LojaVirtual -b -i database/06-cursores-e-estruturas-tsql.sql -o docs/evidencias/roteiro-6-execucao.log
sqlcmd -S "<instancia>" -C -f 65001 -E -d LojaVirtual -b -i database/07-indices-e-performance.sql -o docs/evidencias/roteiro-7-execucao.log
sqlcmd -S "<instancia>" -C -f 65001 -E -d LojaVirtual -b -i database/08-seguranca-e-monitoramento.sql -o docs/evidencias/roteiro-8-execucao.log
```

Use um nome de saída distinto ao repetir um roteiro para preservar evidências anteriores. Para a concorrência do Roteiro 5, abra duas conexões SQLCMD e execute o bloco identificado como Sessão A/B. Para a observação do Roteiro 8, execute `database/08-sessao-observada.sql` em uma conexão, copie o ID retornado e, durante a espera de 60 segundos, rode `database/08-monitor-sessao.sql` na outra com `-v SessaoAlvo=<ID>`. O observador exige permissão de monitoramento já concedida; se ela não existir, registre a limitação sem alterá-la.

## Roteiro 0 — verificação do ambiente

Abra `database/00-verificacao-ambiente.sql` e execute conectado à instância. O script informa versão, edição, tipo de mecanismo e banco atual, sem exibir login ou nome do servidor. Ele interrompe com erro explícito se não identificar SQL Server 2022 ou posterior. Não cria nem altera objetos.

## Roteiro 1 — criação e manipulação

Execute `database/01-criacao-e-manipulacao.sql`. O arquivo cria `LojaVirtual` somente se ainda não existir, cria as cinco tabelas quando ausentes, insere dados de demonstração sem duplicar os registros de referência, executa as atualizações exigidas, exibe as consultas obrigatórias e remove somente o cliente exclusivo de teste sem pedidos.

No final, o próprio script confere os volumes mínimos, os relacionamentos habilitados e a igualdade entre o total de cada pedido e a soma dos itens. O roteiro foi executado e reexecutado em 26/11/2026. A primeira execução criou o banco, aplicou cada atualização uma vez e removeu uma linha de cliente de teste; a segunda não duplicou dados nem repetiu as atualizações. A conferência independente encontrou 5 PKs, 3 restrições UNIQUE, 7 CHECKs e 4 FKs habilitadas e confiáveis. `DBCC CHECKCONSTRAINTS` não reportou violações. Os logs estão em `docs/evidencias/`.

## Roteiro 2 — consultas e análises

Execute `database/02-consultas-e-analises.sql` depois do Roteiro 1. O script adiciona idempotentemente um cliente sem pedidos e executa os filtros, junções, agregações, subconsultas, classificações e síntese gerencial pedidos. A execução de 26/11/2026 encontrou quatro clientes, oito produtos e três pedidos; Bruno Lima acumulava R$ 4.499,00, Informática e Acessórios empataram com três produtos e Diego Alves não tinha pedidos. A saída real está em `docs/evidencias/roteiro-2-execucao.log`.

## Roteiro 3 — views, funções e procedures

Execute `database/03-views-functions-procedures.sql` depois dos Roteiros 0 a 2. O script cria três views, uma função escalar, uma função de tabela inline e duas procedures. Os testes usam referências por e-mail/nome, comparam os subtotais funcionais por item com o resumo da view, filtram por um status existente e NULL, validam cliente com pedidos e um fixture temporário sem pedidos, rejeitam cliente/produto inexistente e preço zero e conferem pela view o preço atualizado. O fixture temporário mantém o teste válido mesmo depois que os roteiros seguintes criam pedidos para Diego.

Em 26/11/2026, a execução criou os sete objetos; o cálculo de exemplo retornou R$ 30,00, a atualização afetou uma linha e a view mostrou Mouse Wireless por R$ 95,00. Os erros esperados foram 51031 (cliente inexistente), 51033 (preço zero) e 51034 (produto inexistente). A primeira tentativa revelou a exigência de `CREATE OR ALTER VIEW` iniciar um lote; o `GO` foi corrigido e a execução posterior passou. Saída em `docs/evidencias/roteiro-3-execucao.log`.

Uma view encapsula uma consulta e não recebe parâmetros; uma function retorna um valor ou tabela e pode ser usada dentro de consultas; uma stored procedure executa uma rotina parametrizada e pode retornar conjuntos, parâmetros `OUTPUT` e realizar alterações.

## Roteiro 4 — triggers, auditoria e estoque

Execute `database/04-triggers-e-auditoria.sql` depois dos Roteiros 0 a 3. O script cria `AuditoriaPrecos`, audita somente mudanças reais de preço e valida a transição para `Pago` usando `inserted`, `deleted`, agregação por produto e bloqueios `UPDLOCK, HOLDLOCK`. O pedido de teste de falta de estoque possui duas linhas do mesmo produto (seis unidades no total) para demonstrar a agregação.

Executado em 26/11/2026: a mudança de estoque isolada não gerou auditoria; três mudanças de preço foram registradas; um pagamento individual e um `UPDATE` com dois pedidos baixaram o estoque corretamente; repetir um pedido Pago não causou nova baixa; a tentativa de pagar seis headsets com quatro disponíveis retornou o erro esperado e manteve o pedido Pendente. Ambas as triggers terminaram habilitadas e `DBCC CHECKCONSTRAINTS` não reportou violações. Saídas em `docs/evidencias/roteiro-4-execucao.log` e `roteiro-4-validacao.log`.

## Roteiro 5 — transações e concorrência

Execute `database/05-transacoes-e-concorrencia.sql` depois dos Roteiros 0 a 4. A procedure rejeita transações externas, inicia uma transação própria, bloqueia o pedido com `UPDLOCK, HOLDLOCK`, grava pagamento, muda o status e aciona a trigger de estoque antes do `COMMIT`. O `CATCH` consulta `XACT_STATE`, faz `ROLLBACK` e propaga o erro.

Em 26/11/2026, pagamento válido, pedido inexistente, pedido já Pago e falta de estoque foram testados. Os erros não deixaram pagamentos parciais; o estoque não mudou no caso rejeitado; `@@TRANCOUNT` e `XACT_STATE()` terminaram em zero. Duas conexões SQLCMD executaram `05-sessao-concorrente.sql` ao mesmo tempo: uma concluiu e a outra foi rejeitada, com exatamente um pagamento e uma unidade de estoque baixada.

O teste de mesmo produto comparou READ COMMITTED (Sessão B: 4 ms) com SERIALIZABLE (Sessão B: 4.410 ms, enquanto a Sessão A manteve a transação por cerca de 6 s). A consulta DMV de espera não retornou linhas durante a amostra; portanto, o resultado documentado é o tempo medido, sem atribuir um `wait_type` observado. As conexões foram abertas separadamente por SQLCMD. O ambiente não tinha SSMS instalado. Os blocos estão nos scripts `05-*`; os logs estão em `docs/evidencias/`.

## Roteiro 6 — cursores e estruturas T-SQL

Execute `database/06-cursores-e-estruturas-tsql.sql` depois dos Roteiros 0 a 5. O script cria `AlertasEstoque`, inclui o produto complementar Cabo HDMI com estoque inicial zero e processa produtos com estoque até cinco. O cursor `cur_Estoque` e o `INSERT INTO ... SELECT` alimentam resultados temporários, que são comparados nos dois sentidos antes de persistir alertas sem duplicação.

Executado em 26/11/2026: o cursor e a operação set based produziram três linhas iguais (Cabo HDMI URGENTE; Headset USB e Cadeira Escritório ATENCAO). O desafio contou um alerta URGENTE e dois ATENCAO. Na amostra de três alertas, os tempos observados foram 0 ms para o cursor e 1 ms para a operação set based; `SET STATISTICS TIME` também foi ligado e desligado no script. Essa amostra é pequena demais para concluir vantagem prática de desempenho. A validação confirmou que estoque e pagamentos não mudaram. Evidência em `docs/evidencias/roteiro-6-execucao.log`.

O cursor usa seis comandos de controle (DECLARE, OPEN, FETCH, WHILE, CLOSE e DEALLOCATE) e executa a lógica por linha. A alternativa set based usa um `INSERT ... SELECT`; para a amostra atual, os dois resultados foram iguais.

## Roteiro 7 — índices e desempenho

Execute `database/07-indices-e-performance.sql` depois dos Roteiros 0 a 6. O script registra os índices preexistentes, compara YEAR com um intervalo semiaberto, cria `IX_Pedidos_Cliente_Data` apenas se ausente, mede os filtros por cliente/data e executa `DBCC SHOW_STATISTICS`. Usa `STATISTICS PROFILE` para plano real e `STATISTICS IO/TIME`. As consultas comparadas são medidas diretamente; a materialização em tabelas variáveis ocorre separadamente, apenas para conferir a igualdade dos resultados.

Executado em 26/11/2026: a consulta principal retornou uma linha; o plano inicial mostrou Clustered Index Scan e o plano posterior Index Seek. Ambos fizeram duas leituras lógicas e reportaram 0 ms. YEAR e intervalo retornaram seis linhas idênticas e duas leituras lógicas cada na tabela `Pedidos`. O filtro por `DataPedido` sozinho fez Index Scan, pois `ClienteID` é a primeira chave do índice composto; o filtro por cliente e período fez Index Seek. A análise de vendas mostrou Clustered Index Scan em `ItensPedido`, Index Scan em `Produtos`, Nested Loops, Stream Aggregate e Sort. Não houve Table Scan porque as tabelas têm índice clusterizado, nem Key Lookup porque a consulta principal foi coberta pelo índice. O índice proposto para `ItensPedido` não foi criado. A base tem poucos registros, então os tempos não demonstram ganho prático; a mudança de operador é observável. As saídas estão em `docs/evidencias/roteiro-7-execucao.log`, `roteiro-7-reexecucao.log` e `roteiro-7-validacao.log`.

O script não remove índices. Se o índice obrigatório já existir no início, a linha de base sem índice não pode ser repetida; o script informa isso e mantém a execução idempotente.

## Roteiro 8 — segurança e monitoramento

Execute `database/08-seguranca-e-monitoramento.sql` depois dos Roteiros 0 a 7. O script cria a view pública sem quantidade de estoque, a role `rl_CatalogoLeitura`, o usuário `usr_CatalogoTeste WITHOUT LOGIN`, a busca parametrizada e as permissões mínimas. A busca usa `sys.sp_executesql` com `@Termo` como parâmetro e `EXECUTE AS OWNER`; isso permite executar a busca sem conceder SELECT na tabela base.

Em 26/11/2026, a view e a procedure de busca funcionaram no contexto do usuário. A leitura direta de `Produtos` foi negada com erro 229; a matriz de permissões foi view SELECT=1, tabela SELECT=0, busca EXECUTE=1, atualização de preço EXECUTE=0 e pagamento EXECUTE=0. Termos comum, inexistente e com apóstrofo foram testados. Um erro controlado confirmou a reversão do contexto no `CATCH`. O procedimento de atualização do Roteiro 3 foi revisado quanto a schema, colunas, tipos, credenciais, validação, transação e ausência de permissão para o papel.

Query Store estava READ_WRITE, com captura AUTO; as consultas de plano/runtime foram executadas sem imprimir o texto SQL. O monitoramento do Roteiro 8 é reproduzido com duas conexões SQLCMD e observa somente o ID explícito da sessão de teste. O resultado contém ID e métricas, sem login, host ou texto SQL. O observador requer permissão já concedida; não há tentativa de contorná-la. O ambiente não tinha SSMS instalado, então não há capturas de interface. Os resumos e a nova evidência sanitizada estão em `docs/evidencias/`.

## Estado final

Os Roteiros 0 a 8 foram executados e validados na ordem. Consulte o README principal para o estado e a finalidade de cada arquivo.
