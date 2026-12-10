# SpendWise — Dados de referência da arquitetura V1

Data de criação: 2026-12-05. Estes fixtures são referências determinísticas para comparar V1 e V2; não são dados de utilizadores nem foram inseridos no store da aplicação.

## Fixture financeira mínima

Período: agosto de 2026. Calendário gregoriano, moeda de teste com valores expressos em unidades monetárias atuais da V1.

| ID | Tipo | Dia | Valor | Regra |
| --- | --- | ---: | ---: | --- |
| income-salary | rendimento | 1 | 1.000 | mês atual |
| expense-rent | despesa | 5 | 500 | pagamento parcial 120 + 80 |
| expense-weekly | despesa semanal | segunda-feira | 25/ocorrência | 5 ocorrências no mês |
| income-next-month | rendimento | 15 | 500 | orçamento em outubro |

Resultados esperados preservados pelos testes V1:

- `expense-rent`: pago 200, por pagar 300, despesa não fechada.
- Saldo disponível da fixture com rendimento e pagamento parcial: 800.
- Despesa semanal: previsto 125 e por pagar 125 sem pagamentos.
- Com pagamento semanal legado de 95: ocorrências pagas 25, 25, 25, 20, 0; por pagar 30.
- Rendimento com `nextMonth`: entra no saldo real, mas não no orçamento do mês de ocorrência.
- Rendimento com mês personalizado: não aparece no resumo do mês de ocorrência e aparece no mês orçamental configurado.

## Fixture de calendário e recorrência

- Fevereiro de 2026: dia 31 normaliza para 28.
- Fevereiro de 2028: dia 31 normaliza para 29.
- Recorrência anual configurada para agosto só aparece a partir do primeiro mês válido e nos agostos posteriores.
- Recorrência semanal ativada em 26 de agosto de 2026 ignora dias anteriores e mantém os dias válidos no mês seguinte.
- Uma exclusão mensal oculta apenas o mês indicado.
- Desativação a partir do mês seguinte preserva o mês atual e elimina a projeção futura da V1.

## Fixture de backup

- Backup com dois `SpendAccount` com o mesmo UUID deve falhar na validação de integridade.
- Round-trip encriptado de `Data("SpendWise backup".utf8)` com a palavra-passe de teste deve produzir a versão corrente e recuperar os bytes originais.

## Limitações da referência V1

Estes dados cobrem regras de cálculo já testadas, mas não constituem ainda uma especificação de todos os domínios. Faltam fixtures persistentes para saldos de crédito/poupança, transferências, planeamentos, migração V1→V2, ocorrência materializada e reconciliação. Esses casos devem ser acrescentados antes da Fase 6.

