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
| Histórico de pagamentos por mês/ID | Pendente | ContentView usa histórico global para lista, edição, eliminação, reparação de contas e fallback de análises |
| Transações/pagamentos/exclusões por período | Pendente | Preservar recorrências, orçamento deslocado, atrasos e regras de pagamento |
| Paginação de listas extensas | Pendente | Não limitar totais financeiros; preservar pesquisa/filtros |
| Saldos persistidos | Pendente | Inventariar todas as escritas e reutilizar fórmulas atuais; incluir reversões e transferências |
| Resumos mensais persistidos | Pendente | Invalidar períodos efetivamente afetados |
| Recorrências materializadas | Pendente | Evitar contagem dupla, preservar pagamentos automáticos |
| Xcode, regressão e benchmarks | Pendente | Acesso GitHub apenas; não foi executado build |

## Próxima ação
Separar leituras de histórico de pagamentos da consulta global, primeiro nos consumidores de leitura, depois nas mutações. Preservar observação SwiftData, erros de fetch e semântica de alterações pendentes. Não trocar indiscriminadamente uma query global por uma query mensal se consumidores ainda precisarem de históricos anteriores.

## Validação
Comparar com main em stores fictícias: pagamentos parciais, reversões, recorrências semanais, despesas em atraso, rendimentos para outros meses, transferências, créditos, poupanças e planeamentos. Verificar listas com mais de uma página. Medir arranque, mudança de mês e save com históricos crescentes. Nenhum resultado de compilação ou performance foi confirmado.
