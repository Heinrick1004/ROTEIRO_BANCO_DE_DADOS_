# Evidências

Esta pasta preserva saídas reais do SQLCMD. Nenhuma evidência ou métrica foi criada antecipadamente. O ambiente não tinha SSMS instalado, então não há capturas de interface.

- `roteiro-0-verificacao.log`: saída real da verificação de versão;
- `roteiro-1-reexecucao.log`: saída real da segunda execução do Roteiro 1, que confirma repetibilidade;
- `roteiro-1-validacao-estrutura.log`: contagens, chaves, restrições, preço histórico e `DBCC CHECKCONSTRAINTS`.
- `roteiro-2-execucao.log`: saída real das consultas e da síntese gerencial do Roteiro 2.
- `roteiro-3-execucao.log`: saída real dos testes de views, funções e procedures.
- `roteiro-3-auditoria.log`: reexecução após a auditoria; registra ClienteID na view, uso da função em cada item e igualdade entre o cálculo funcional e a view.
- `roteiro-4-execucao.log` e `roteiro-4-validacao.log`: auditoria, estoque, pagamentos de teste, estado final das triggers e checagem de restrições.
- `roteiro-4-auditoria*.log`: reexecuções da trigger após as correções do Roteiro 3.
- `roteiro-5-execucao.log`, `roteiro-5-reexecucao.log` e `roteiro-5-validacao.log`: transações, rollback, pedidos e estado final;
- `roteiro-5-auditoria.log`: reexecução das validações transacionais após os ajustes da auditoria.
- `roteiro-5-concorrencia-A.log`, `roteiro-5-concorrencia-B.log` e `roteiro-5-concorrencia-validacao.log`: duas tentativas simultâneas do mesmo pagamento;
- `roteiro-5-read-committed-*.log` e `roteiro-5-serializable-*.log`: comparação de tempos e consulta observadora de bloqueios.
- `roteiro-6-execucao.log`: comparação real entre cursor e operação set based, contagem de alertas e estatísticas de tempo.
- `roteiro-6-auditoria.log`: confirmação do `CURSOR_STATUS` após execução normal e erro controlado, além da comparação set based.
- `roteiro-7-execucao.log`, `roteiro-7-reexecucao.log` e `roteiro-7-validacao.log`: perfis reais, IO/tempo, `SHOW_STATISTICS` e definição do índice.
- `roteiro-7-auditoria.log`: medições diretas de `YEAR` e intervalo, com perfil real, IO/TIME e equivalência das seis linhas.
- `roteiro-8-validacao.md`: resumo real de permissões, busca parametrizada, Query Store e validação sem dados de login/host.
- `roteiro-8-auditoria.log`: reexecução dos testes de permissão e busca sem imprimir login ou host.
- `roteiro-8-monitoramento-sessao-A.log` e `roteiro-8-monitoramento-sqlcmd-B.log`: duas conexões SQLCMD; o observador retorna somente ID e métricas da sessão de teste.
- `validacao-final.log`: conferência somente de leitura dos objetos, permissões, índice, Query Store, transações e restrições.

Os arquivos são saídas SQLCMD, não capturas de tela.
