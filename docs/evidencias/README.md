# Evidências

Guarde aqui capturas reais do SSMS e saídas relevantes depois de executar os roteiros. Nenhuma evidência ou métrica foi criada antecipadamente.

- `roteiro-0-verificacao.log`: saída real da verificação de versão;
- `roteiro-1-reexecucao.log`: saída real da segunda execução do Roteiro 1, que confirma repetibilidade;
- `roteiro-1-validacao-estrutura.log`: contagens, chaves, restrições, preço histórico e `DBCC CHECKCONSTRAINTS`.
- `roteiro-2-execucao.log`: saída real das consultas e da síntese gerencial do Roteiro 2.
- `roteiro-3-execucao.log`: saída real dos testes de views, funções e procedures.
- `roteiro-4-execucao.log` e `roteiro-4-validacao.log`: auditoria, estoque, pagamentos de teste, estado final das triggers e checagem de restrições.
- `roteiro-5-execucao.log`, `roteiro-5-reexecucao.log` e `roteiro-5-validacao.log`: transações, rollback, pedidos e estado final;
- `roteiro-5-concorrencia-A.log`, `roteiro-5-concorrencia-B.log` e `roteiro-5-concorrencia-validacao.log`: duas tentativas simultâneas do mesmo pagamento;
- `roteiro-5-read-committed-*.log` e `roteiro-5-serializable-*.log`: comparação de tempos e consulta observadora de bloqueios.
- `roteiro-6-execucao.log`: comparação real entre cursor e operação set based, contagem de alertas e estatísticas de tempo.
- `roteiro-7-execucao.log`, `roteiro-7-reexecucao.log` e `roteiro-7-validacao.log`: perfis reais, IO/tempo, `SHOW_STATISTICS` e definição do índice.
- `roteiro-8-validacao.md`: resumo real de permissões, busca parametrizada, Query Store e validação sem dados de login/host.
- `validacao-final.log`: conferência somente de leitura dos objetos, permissões, índice, Query Store, transações e restrições.

Os arquivos atuais são saídas do SQLCMD, não capturas de tela do SSMS.
