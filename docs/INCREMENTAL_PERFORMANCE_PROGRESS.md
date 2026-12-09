# SpendWise — Otimização incremental

## Regras permanentes
- Trabalhar exclusivamente em refactor/incremental-performance, criada de main. Preservar todas as outras branches.
- Interface, navegação, formulários, entidades e regras de negócio originais são a referência. Reutilizar MoneyCalculationService e os cálculos originais. Não reimplementar a app nem impor os modelos V2 experimentais.
- Reduzir dados em memória: consultas por mês/data/ID; paginação para listas grandes com ordenação estável, sem truncagem silenciosa. Totais e regras financeiras abrangem todos os registos relevantes, não apenas a página visível.
- Persistir saldos/resumos quando seguro, invalidar apenas períodos afetados. Materializar recorrências apenas com preservação das regras originais.
- Migração dos dados antigos não é requisito; nunca apagar dados automaticamente. Testar com stores isoladas.
- Continuar tarefas independentes quando houver bloqueios. Registar alterações, evidências e próxima ação antes de terminar uma sessão.

## Estado atual
| Tarefa | Estado | Evidência |
|---|---|---|
| Auditoria por intervalo | Implementado, não compilado | be6d5b8f224f426d0d283d4e1136a31a0b71177d |
| Remover consulta inútil de movimentos de planeamentos no root | Implementado, não compilado | 58fde2562e21601affdcadf715c50c6bba9ac785 |
| Histórico de pagamentos por mês/ID | Implementado no ContentView, não compilado | 66a49bced6b258737e4da6035770c37395fea511 — lista/calendário por mês, detalhes por transação e mês, fallback de análises por data de pagamento, mutações por ID, reparação em lotes de 200 |
| Transações/pagamentos/exclusões por período | Pendente | Preservar recorrências, orçamento deslocado, atrasos e regras de pagamento |
| Paginação de listas extensas | Parcial | Reparação de histórico em lotes de 200 com enumerate; listas interativas ainda sem paginação. Teste de 450 pagamentos em três páginas adicionado, não executado |
| Saldos persistidos | Pendente | Inventariar todas as escritas e reutilizar fórmulas atuais; incluir reversões e transferências |
| Resumos mensais persistidos | Pendente | Invalidar períodos efetivamente afetados |
| Recorrências materializadas | Pendente | Evitar contagem dupla, preservar pagamentos automáticos |
| Índices SwiftData | Implementado, não compilado | 4bdccfd95dd93f92df1dcc83e02b790e4e9a283a — data de auditoria, mês de transações, mês/ID de pagamentos e exclusões, data de pagamento | 
| Xcode, regressão e benchmarks | Pendente | Acesso GitHub apenas; não foi executado build. Teste de consulta/paginação 4e760e8c829baf2118643db282ef430269627adc |

## Próxima ação
O ContentView passou de 13 para 10 consultas globais. Confirmar build e teste adicionados no Xcode quando disponível. Próxima implementação: rever TransactionEditor.swift (queries de pagamentos, histórico e exclusões; atenção à transferência de pagamentos para nova ocorrência e à edição de meses futuros) e MoneyCalculationService.swift/MoneyDomain.swift (calcular candidatos por mês sem perder recorrências iniciadas no passado, rendimento atribuído a outro mês ou pagamentos/exclusões especiais). Desenvolver leitura mensal reutilizando as fórmulas originais; retirar as queries globais só depois de migrar os consumidores que precisam de histórico. Inventariar escritas antes de persistir saldos/resumos. Introduzir paginação real de listas com agregados completos independentes; não confundir lotes de manutenção com paginação de interface.

## Validação
Comparar com main em stores fictícias: pagamentos parciais, reversões, recorrências semanais, despesas em atraso, rendimentos para outros meses, transferências, créditos, poupanças e planeamentos. Verificar listas com mais de uma página. Medir arranque, mudança de mês e save com históricos crescentes. Nenhum resultado de compilação ou performance foi confirmado.
