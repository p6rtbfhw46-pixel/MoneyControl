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
| Transações/pagamentos/exclusões por período | Parcial, não compilado | cb3d65e87096f79d99817187998646e4b9e6a249 — lista/calendário consultam candidatos do mês, pagamentos, exclusões e recebimentos do período via ScopedCurrentAccountMonth; serviço e componentes existentes. Consultas globais ainda necessárias noutros consumidores. |
| Editor por ID | Implementado, não compilado | 63fe237725a6207ca5abd06c4d97dc58196c44ca + 92ce42f41ce2c0d8cd5e4c2b7bb129d028d225eb — pagamentos, exclusões, histórico e movimentos ligados; valor transferido explicitamente ao destacar ocorrência. |
| Paginação de listas extensas | Parcial | Reparação de histórico em lotes de 200 com enumerate; listas interativas ainda sem paginação. Teste de 450 pagamentos em três páginas adicionado, não executado |
| Saldos persistidos | Parcial, não compilado | 03e09e7a6b929db45fafba1938c762ff36edcc02 — campos opcionais e índices de movimentos. aa2ab04e24022e828927750b44729df1d30c3774 — PersistedBalanceMaintenance com reconciliação por ID e rebuild, reutilizando fórmulas originais. Ainda não ligado a todas as escritas nem utilizado nos ecrãs. |
| Resumos mensais persistidos | Pendente | Invalidar períodos efetivamente afetados |
| Recorrências materializadas | Pendente | Evitar contagem dupla, preservar pagamentos automáticos |
| Índices SwiftData | Implementado, não compilado | 4bdccfd95dd93f92df1dcc83e02b790e4e9a283a — data de auditoria, mês de transações, mês/ID de pagamentos e exclusões, data de pagamento | 
| Xcode, regressão e benchmarks | Pendente | Acesso GitHub apenas; não foi executado build. Teste de consulta/paginação 4e760e8c829baf2118643db282ef430269627adc |

## Próxima ação
Confirmar build e testes no Xcode quando disponível. ContentView mantém 10 queries globais para consumidores ainda não migrados; a lista/calendário já tem queries de âmbito mensal, mas isto não elimina ainda o carregamento global. Verificar paridade dos filtros, ordenação e callbacks de calendário, inclusive recorrências antigas e rendimento deslocado de mês. Migrar os restantes consumidores, começando pelos resumos mensais e cálculos de rendimento atribuído; integrar PersistedBalanceMaintenance nas operações de escrita, incluindo IDs antigos e novos quando se muda a conta de um movimento, antes de ativar leituras de persistedBalance. Garantir gravação no mesmo contexto, incluindo operações atualmente dependentes de autosave. Reconciliar no arranque/importação e testar reversões. Inventário inicial: ContentView, TransactionEditor, AccountsViews, CreditViews, SavingsViews, PlanningViews, SettingsEditor e InitialSetupWizardView. Materializar ocorrências com ID estável e relação a pagamentos sem duplicação, mantendo ExpensePayment e PaymentHistoryEntry até validar equivalência. Implementar paginação real de listas com agregados completos independentes. Não alterar UI, textos, traduções, navegação, regras de negócio nem requisitos não funcionais existentes.

## Validação
Comparar com main em stores fictícias: pagamentos parciais, reversões, recorrências semanais, despesas em atraso, rendimentos para outros meses, transferências, créditos, poupanças e planeamentos. Verificar listas com mais de uma página. Medir arranque, mudança de mês e save com históricos crescentes. Nenhum resultado de compilação ou performance foi confirmado.
