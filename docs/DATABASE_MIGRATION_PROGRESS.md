# SpendWise — Progresso da migração V2

Atualizado em 2026-12-05. Estado: Fase 1 iniciada e integração funcional V2 em curso. O arranque normal usa exclusivamente o store persistente V2 isolado; o restore continua a suportar V1 de forma explícita e temporária.

## Checklist

- [x] Inventariar modelos SwiftData e schema atual.
- [x] Inventariar `@Query`, `FetchDescriptor` e `ModelContext`.
- [x] Identificar pontos distribuídos de criação, atualização, eliminação e `save()`.
- [x] Analisar recorrências, exclusões, pagamentos parciais e orçamento do mês seguinte.
- [x] Analisar créditos, poupanças, planeamentos, contas, transferências e auditoria.
- [x] Analisar backup/importação/exportação e confirmar ausência de CloudKit ativo.
- [x] Confirmar deployment targets e APIs condicionais observadas.
- [x] Consultar documentação Apple atual de SwiftData sobre migração, índices, concorrência e CloudKit.
- [x] Criar arquitetura recomendada.
- [x] Criar plano faseado e estratégia de recuperação.
- [x] Criar testes/medições propostas.
- [x] Aprovação do utilizador.
- [x] Fixar representação monetária: `Int64` em unidades mínimas persistidas; `Decimal` para cálculos intermédios, percentagens e juros.
- [x] Fixar CloudKit fora do âmbito da implementação, mantendo preparação arquitetural.
- [x] Fixar identidade estável/determinística de ocorrências e janela atual + 12 meses.
- [x] Fixar centralização financeira, `operationID` e `AccountMovement` obrigatório para efeitos em contas.
- [x] Fixar saldos persistidos para `SpendAccount`, `CreditAccount` e `SavingAccount`.
- [x] Fixar análises anuais baseadas em `MonthlySummary`.
- [x] Corrigir a documentação para 15 modelos SwiftData persistidos e distinguir o `@ModelActor`.
- [~] Executar baseline de testes e benchmarks da V1 (testes e arranque concluídos; benchmark controlado interrompido por duração excessiva).
- [x] Criar fixtures de referência em `docs/DATABASE_V1_BASELINE_REFERENCE.md`.
- [x] Registar benchmark de arranque e limitações em `docs/DATABASE_V1_BASELINE_BENCHMARK.md`.
- [~] Implementar schema V2 (17 modelos paralelos e preview container isolado; ainda não registado no container ativo).
- [~] Preparar conversão única do backup V1 de desenvolvimento (snapshots/drafts puros criados; ferramenta, relatório e importação ainda pendentes).
- [x] Implementar materialização de recorrências no preview isolado.
- [x] Implementar saldos/resumos persistidos no preview isolado.
- [ ] Migrar leituras e escritas.
- [ ] Executar testes e benchmarks.
- [ ] Validar conversão/importação dos dados pessoais de desenvolvimento.
- [ ] Remover legado antes da primeira publicação V2.

## Decisões tomadas

- Manter SwiftData e o store local como base da V2.
- Persistir valores monetários como `Int64` em unidades mínimas, sem assumir duas casas decimais; centralizar `Decimal`, conversão e arredondamento.
- Separar configuração (`RecurringTransaction`) de ocorrência (`MonthlyTransaction`).
- Persistir `MonthlyPeriod` e `MonthlySummary`.
- Manter `AccountMovement` como livro de reconciliação e adicionar saldo persistido a `SpendAccount`.
- Centralizar mutações financeiras em serviços.
- Materializar o mês atual e os 12 meses seguintes de forma incremental e idempotente.
- Não ativar CloudKit nesta fase.
- Não remover modelos antigos antes de migração, comparação e recuperação serem validadas.
- CloudKit não faz parte desta implementação; a preparação limita-se a IDs estáveis, versões, tombstones e operações idempotentes.
- `CreditAccount` e `SavingAccount` também terão saldos persistidos e históricos reconciliáveis.
- As análises anuais consultarão resumos mensais persistidos e detalhes apenas por predicates específicos.
- `operationID` identifica a operação lógica e pode ser partilhado por múltiplos efeitos; a unicidade pertence ao `effectID`/papel do efeito, não ao `operationID`.
- A geração só avança o marcador após inserção completa e `save()` bem-sucedido; falhas retomam por identidade de ocorrência sem duplicados.
- Foram criados `MoneyControl/DatabaseV2Models.swift` e os modelos paralelos `MonthlyPeriodV2`, `RecurringTransactionV2`, `MonthlyTransactionV2` e `MonthlySummaryV2`; o sufixo `V2` evita colisões durante a fase expand.
- Criado `MoneyControl/DatabaseV2MigrationDrafts.swift`: transforma snapshots legados em drafts `Sendable`, com conversão `Double` → `Decimal` → `Int64`, identidade estável baseada no UUID legado, revisão inicial, período orçamental e clamp de dias inválidos. Ainda não escreve na store.
- Criados no target de testes `MoneyControl/MoneyControlTests/DatabaseV2BackupMigrationReport.swift` e respetivos testes: contrato determinístico de relatório com checksum SHA-256, contagens das 15 coleções V1, IDs preservados, ocorrências materializadas, diferenças monetárias e avisos. Não é dependência do target de produção.
- Criados no target de testes `MoneyControl/MoneyControlTests/DatabaseV2DevelopmentBackupConverter.swift` e `DatabaseV2DevelopmentBackupConverterTests.swift`: conversão parcial de `BackupTransaction` para drafts V2, incluindo `recurrenceMonth`, com bloqueios explícitos para domínios ainda não mapeados, ausência de contas, writer/importer V2 e configurações fora do JSON. O resultado parcial não pode ser importado.
- Os testes de drafts, relatório e conversor foram executados em conjunto: 5/5 passaram. A conversão continua deliberadamente sem efeitos persistidos e sem acesso a qualquer backup pessoal.
- O conversor de desenvolvimento passou a conservar também drafts brutos de todos os 15 domínios V1, separados dos drafts financeiros V2 já normalizados. Isto preserva os campos originais enquanto os mapeamentos relacionais são concluídos; 2/2 testes do conversor passaram (`incompleteSourceIsConvertedToDraftsButBlockedFromImport`, `converterKeepsLegacyDomainDraftsAndStableV2DraftsSeparate`).
- A migração automática do store V1 foi retirada da estratégia de produção. A Fase 6 passa a ser uma conversão única de backup, executada numa ferramenta/target temporário e arquivável, seguida de importação pelo mecanismo normal V2.
- Instalações novas devem criar diretamente o schema V2. A limpeza pré-publicação passa a ser uma fase obrigatória para remover modelos, serviços, queries e conversores exclusivos da V1 do target distribuído.
- Criado `MoneyControl/MoneyControlTests/DatabaseV2FinancialMigrationDrafts.swift`: normalização temporária de pagamentos, histórico de pagamentos, exclusões, contas, movimentos de conta, créditos e poupanças. Os drafts preservam IDs legados, separam `operationID` de `effectID`, derivam identidades determinísticas e convertem valores com escala monetária explícita. Continuam sem persistência e fora do target de produção.
- O resultado do conversor passou a expor `financialDrafts` além dos drafts brutos V1 e dos drafts de transações/recorrências V2. Foram validados os drafts de conta e conversão de saldo (`100` → `10_000` unidades mínimas em EUR) nos testes do conversor.
- Criado `MoneyControl/MoneyControlTests/DatabaseV2PlanningAuditMigrationDrafts.swift`: drafts temporários para auditoria, planeamentos, tipos de item, itens e movimentos de planeamento. Os movimentos recebem `operationID` e `effectID` determinísticos; os valores monetários são convertidos para unidades mínimas sem criar efeitos financeiros.

## Problemas/conflitos encontrados

- O `SpendWiseMigrationPlan` atual não tem stages; só existe `SpendWiseSchemaV1`.
- A proposta menciona sincronização, mas o container usa `cloudKitDatabase: .none` e o projeto não apresenta uma configuração CloudKit ativa.
- Existem muitas `@Query` amplas e cálculos em memória; apenas o worker de cálculo usa `FetchDescriptor`, ainda de forma global.
- Mutação financeira está espalhada por várias views, sem um único serviço transacional.
- Saldos atuais são derivados de movimentos carregados, não persistidos.
- O formato de dinheiro atual é `Double`; a migração para `Int64` exige definir escala por moeda, arredondamento e relatório de diferenças.
- O deployment target da app é iOS 26.0; targets de testes estão em iOS 26.5.
- O backup JSON documentado cobre entidades persistidas, mas ainda não foi provado que inclui AppStorage, UserDefaults, Keychain ou ficheiros auxiliares; estes mecanismos precisam de inventário e decisão antes da conversão pessoal.
- A limitação principal da nova estratégia é que o conversor de backup ainda não existe como ferramenta executável e a importação V2 completa ainda não foi validada num dispositivo limpo.

## Testes realizados nesta fase

- Inspeção estática dos ficheiros do projeto e das ocorrências de modelos, queries, descriptors, contexts e mutações.
- Leitura dos testes existentes de domínio/backup.
- Consulta da documentação Apple de `SchemaMigrationPlan`, `Index`, `ModelContainer`, concorrência SwiftData e compatibilidade CloudKit.
- Scheme `MoneyControl`: 40/40 testes passaram, 0 falharam, 0 skipped, 0 não executados.
- Scheme `MoneyControl Full Tests`: `MoneyControlUITests/testLaunchPerformance()` passou; média de arranque 0,704 s em 5 medições, desvio relativo 1,695%.
- Ambiente do benchmark: iPhone 13 físico, iOS 27.2.1, arm64.
- A tentativa inicial no scheme `MoneyControl` foi recusada porque o teste de performance estava desativado; não foi alterado o test plan. Foi usado o scheme Full Tests já existente, onde o teste está ativo.
- Não foi executada migração, geração de massa persistente nem alteração de modelos.
- O harness controlado de V1 compilou, mas a execução dos quatro volumes ficou sem resultados dentro de um intervalo razoável e foi interrompida; não há métricas inventadas para esses cenários.
- `BuildProject(buildForTesting: true)` passou após a criação dos modelos paralelos V2 (8,901 s, 0 erros).
- Criados `MoneyControl/DatabaseV2Schema.swift` e `MoneyControl/MoneyControlTests/DatabaseV2SchemaTests.swift`. O preview container é em memória, sem CloudKit, e não abre nem modifica a store de produção.
- Testes V2 executados no scheme `MoneyControl Full Tests`: 2/2 passaram (`previewSchemaCreatesPeriodAndSummary`, `occurrenceIdentityDoesNotDependOnEditableFields`).
- Criados `MoneyControl/MoneyV2Value.swift` e `MoneyControl/DatabaseV2Repositories.swift`, com conversão centralizada `Double` legado → `Decimal` → `Int64`, escala monetária explícita, consultas por `periodKey`, limite, offset e ordenação persistente.
- Testes de repositórios e dinheiro executados no scheme `MoneyControl Full Tests`: 2/2 passaram (`periodQueryAndTransactionQueryAreScopedToPeriod`, `legacyDoubleConversionUsesExplicitScale`).
- Criados `MoneyControl/DatabaseV2RecurrenceService.swift` e `MoneyControl/MoneyControlTests/DatabaseV2RecurrenceServiceTests.swift`, com marcador persistido, janela atual + 12 meses, períodos mensais/trimestrais/semestrais/anuais/semanais e geração idempotente sem pagamentos ou `AccountMovement`.
- Teste de recorrência executado no scheme `MoneyControl Full Tests`: 1/1 passou (`monthlyRecurrenceMaterializesCurrentMonthAndTwelveFutureMonthsIdempotently`).
- Acrescentados ao preview V2 `SpendAccountV2`, `AccountMovementV2`, `CreditAccountV2` e `SavingAccountV2`, com saldos persistidos e `effectID` separado de `operationID`.
- Criado `MoneyControl/DatabaseV2PaymentService.swift`: pagamentos parciais atualizam a ocorrência, o saldo e o movimento associado numa única operação de contexto; efeitos repetidos pelo mesmo `effectID` são ignorados.
- Teste financeiro executado no scheme `MoneyControl Full Tests`: 1/1 passou (`partialPaymentsUpdateBalanceAndCreateOneEffectPerOperation`).
- Criados `MoneyControl/DatabaseV2TransferService.swift` e `MoneyControl/DatabaseV2AssetMovementService.swift`, cobrindo transferências com duas pernas e movimentos reconciliáveis de crédito/poupança.
- Testes executados no scheme `MoneyControl Full Tests`: transferência 1/1 passou (`transferUsesSharedOperationIDAndTwoEffectsIdempotently`); crédito/poupança 1/1 passou (`creditAndSavingBalancesUseReconciliableHistories`).
- Criados `MoneyControl/DatabaseV2PlanningService.swift` e modelos `PlanningV2`, `PlanningItemV2` e `PlanningMovementV2`. Movimentos de planeamento são idempotentes e o fecho do planeamento é persistido; efeitos reais em contas continuam obrigados a passar pelo serviço financeiro comum.
- Teste de planeamento executado no scheme `MoneyControl Full Tests`: 1/1 passou (`planningMovementIsIdempotentAndPlanningCanClose`).
- Criados `MoneyControl/DatabaseV2SummaryService.swift` e `MoneyControl/DatabaseV2IntegrityService.swift`, distinguindo projetado/real, persistindo resumos por período e permitindo detetar/reconstruir saldos a partir de `AccountMovementV2`.
- Testes de resumo e integridade executados no scheme `MoneyControl Full Tests`: 2/2 passaram (`summarySeparatesProjectedAndActualValues`, `integrityServiceDetectsAndRebuildsPersistedBalance`).
- Criado `MoneyControl/MoneyControlTests/DatabaseV2MigrationDraftTests.swift`; testes de identidade estável, conversão monetária, periodicidade, mês orçamental e fevereiro bissexto: 2/2 passaram (`migrationPreservesStableIdentityAndConvertsLegacyMoney`, `migrationClampsInvalidCalendarDaysWithoutChangingIdentity`).
- A estratégia de backup V1→V2 foi reavaliada: não será criada migração automática do store no arranque; a conversão pessoal será feita sobre cópia validada, com relatório e importação numa instalação V2 limpa. Ainda não foram tocados dados pessoais nem executada conversão.
- Build de testes após o relatório de backup: passou sem erros (3,852 s). Testes do relatório no scheme `MoneyControl Full Tests`: 2/2 passaram (`reportCapturesAllLegacyCollectionsAndDoesNotApproveIncompleteImport`, `reportRoundTripPreservesChecksumsAndFinancialDifferences`).
- Build após o conversor parcial: passou sem erros (11,960 s). Teste do conversor no scheme `MoneyControl Full Tests`: 1/1 passou (`incompleteSourceIsConvertedToDraftsButBlockedFromImport`).
- Build após os drafts financeiros e integração no conversor: passou sem erros (5,399 s). Os dois testes do conversor passaram, incluindo a exposição dos drafts financeiros.
- A execução do scheme `MoneyControl Full Tests` iniciou os 61 testes em paralelo, mas ficou retida nos benchmarks V1 de 1.000/10.000/50.000/100.000 movimentos. Não foram esperados resultados adicionais nem inventadas métricas; os testes V2 relevantes observados no log passaram, incluindo os dois do conversor, os dois de migração, os dois do relatório, a conversão monetária e a identidade de ocorrência. A execução integral foi interrompida por duração excessiva do runner.
- Por decisão de continuidade, os benchmarks V1 não serão repetidos nesta fase. A limitação e a ausência de métricas para os quatro volumes permanecem registadas; o trabalho prossegue na preparação V2.
- Build após os drafts de planeamentos/auditoria: passou sem erros (7,232 s). Testes direcionados do conversor: 2/2 passaram.
- Criado `MoneyControl/MoneyControlTests/DatabaseV2PlanningAuditMigrationDraftTests.swift`: valida preservação de relações entre planeamento, tipo, item e movimento, conversão monetária de auditoria/planeamento e identidade de efeitos de planeamento. Teste direcionado: 1/1 passou.
- A ordem de execução foi repriorizada: consolidar V2, criar store persistente isolada, integrar conta corrente, integrar restantes áreas, criar backup V2 nativo, só depois concluir/validar a conversão pessoal, executar regressão/performance e remover o legado antes da publicação. Novos desenvolvimentos exclusivos do conversor ficam suspensos até existir uma V2 funcional.
- `SpendWiseV2PreviewContainer.makePersistent(at:)` cria uma store V2 em disco com URL explícita, CloudKit desativado e schema isolado; nunca referencia o container V1. `DatabaseV2PersistentStoreTests` confirmou persistência após fechar/reabrir o container e leitura limitada ao período, resumo e contas associadas às ocorrências.
- Criado `MoneyControl/CurrentAccountV2Repository.swift`, que devolve snapshots `Sendable` da conta corrente usando apenas transações do `periodKey`, resumo do período e saldos das contas referenciadas pelas transações. Inclui `fetchLimit`/`fetchOffset` e não gera recorrências nem recalcula históricos durante a leitura.
- Consolidadas as lacunas de persistência V2: adicionados `PaymentHistoryEntryV2`, `RecurrenceExclusionV2` e `AuditLogEntryV2`, registados no schema isolado. `PaymentServiceV2` passa a persistir uma entrada de histórico por efeito, com `operationID` e `effectID`, dentro do mesmo save/rollback do movimento e do saldo.
- Build após a consolidação: passou sem erros (10,755 s). Testes direcionados V2: 4/4 passaram — pagamentos parciais/histórico, reabertura da store persistente, schema e transferências idempotentes. Os benchmarks V1 não foram repetidos, conforme decisão aprovada.
- Preparada a integração da conta corrente com `CurrentAccountV2ViewModel`: a leitura é limitada ao `periodKey`, usa resumo persistido, paginação de transações e saldos persistidos das contas referenciadas. O ViewModel não está ainda ligado à UI V1. Build após esta alteração: passou sem erros (10,280 s); testes direcionados do ViewModel e da store persistente: 2/2 passaram.
- `PaymentServiceV2` passou a reconstruir o `MonthlySummaryV2` do período dentro da mesma unidade de persistência, sem save intermédio; o saldo, a ocorrência, o histórico de pagamento, o movimento de conta e o resumo são persistidos juntos ou revertidos juntos. A abertura existente do resumo é preservada quando a atualização é incremental. Build: passou sem erros (6,720 s); testes financeiros direcionados: 4/4 passaram.
- Criado `RecurrenceExclusionServiceV2` para persistir exclusões e cancelamentos como tombstones idempotentes, marcar ocorrências já materializadas e impedir a sua recriação futura. A geração consulta estes tombstones antes de inserir ocorrências. Build: passou sem erros (11,269 s); testes de recorrência e exclusão: 2/2 passaram.
- Criado `AuditLogServiceV2` com `eventIdentity` única e idempotente. Os pagamentos V2 passam a criar a entrada de auditoria no mesmo contexto transacional do histórico, movimento, saldo e resumo. Build: passou sem erros (10,634 s); testes direcionados de pagamento, schema e exclusão: 3/3 passaram.
- `AccountMovementV2` passou a guardar `relatedAccountID`; as duas pernas de uma transferência recebem referências cruzadas, mantendo o mesmo `operationID` e permitindo reconciliação relacional explícita. Build: passou sem erros (6,956 s); testes de transferência, pagamento e schema: 3/3 passaram.
- Consolidação dos serviços V2 avançou para uma fachada comum `SpendWiseV2Services`, reunindo recorrências, pagamentos, resumos, transferências, ativos, planeamentos, exclusões, auditoria, integridade e conta corrente no mesmo `ModelContext`.
- Criado o modo de desenvolvimento `--v2-development`: usa exclusivamente uma store persistente em `Application Support/SpendWise/V2Development/SpendWiseV2.sqlite`, sem abrir nem migrar a store V1. Criada `V2DevelopmentRootView` para consultar o período atual, resumo persistido, contas e movimentos V2.
- A leitura da conta corrente V2 está preparada e exercitada pelo ViewModel/repositório; a UI funcional completa da conta corrente ainda não substitui a UI V1, por decisão de manter fallback seguro durante esta fase.
- As restantes áreas têm os serviços V2 centralizados e testáveis, mas ainda falta ligar cada editor/view funcional à fachada V2 e concluir os fluxos de escrita de créditos, poupanças e planeamentos.
- Build após o ambiente V2: passou sem erros (10,270 s). Testes V2 direcionados: 5/5 passaram — ViewModel, store persistente, pagamento/resumo/auditoria, exclusões/recorrências e transferências.
- As operações V2 de créditos, poupanças e planeamentos passaram a escrever também auditoria idempotente no mesmo contexto da respetiva alteração de saldo/movimento. Os históricos continuam a ser a fonte de reconciliação e não criam efeitos adicionais em `SpendAccountV2`. Build: passou sem erros (7,106 s); testes direcionados de ativos, planeamentos e pagamentos: 3/3 passaram.
- Criados os schemes partilhados `MoneyControl Full Tests` (com os quatro benchmarks V1 excluídos) e `MoneyControl V1 Benchmarks` (execução dedicada). O `XcodeListSchemes` confirmou os três schemes disponíveis (`MoneyControl`, `MoneyControl Full Tests`, `MoneyControl V1 Benchmarks`).
- A suite normal chegou aos testes UI e ficou pendente após o primeiro teste UI aprovado; foi interrompida. Não existe ainda resultado integral da suite normal. O build V2 passou e os testes direcionados da store persistente passaram 1/1.

## Cálculos financeiros atuais documentados

- `MoneyCalculationService.monthSummary(in:)`: soma rendimentos e despesas previstos no mês, respeita alocação orçamental, exclusões e multiplicidade semanal.
- `paidAmount(for:in:occurrenceDay:)`: soma pagamentos por transação/mês, distribui pagamentos semanais por ocorrência e limita o total ao previsto.
- `isPaid`: considera a ocorrência liquidada quando o pago atinge o valor previsto.
- `accountSummary(until:)`: calcula saldo disponível com rendimentos devidos até à data e apenas despesas pagas, incluindo regras de saldo de abertura e rendimentos recorrentes.
- `annualBalancePoints(in:paidOnly:)`: recalcula pontos mensais para análises anuais a partir das coleções de transações/pagamentos/exclusões.
- Regras de calendário: dia inexistente usa o último dia do mês; recorrências semanal/mensal/trimestral/semestral/anual respeitam ativação, fim, desativação e exclusões.
- Regra orçamental: `currentMonth`, `nextMonth` e mês personalizado distinguem o saldo real do mês de orçamento.
- As fórmulas atuais operam sobre `Double` e coleções em memória; esta é uma limitação baseline, não uma decisão V2.

## Trabalho pendente

Fase 0 está encerrada com limitações documentadas. A baseline de massa V1 não será repetida nesta fase. A consolidação V2 avançou com 17 modelos, store persistente isolada, conversão monetária centralizada, repositórios limitados por período, materialização incremental idempotente, serviços financeiros, resumos, reconciliação e integração funcional inicial. A conta corrente V2 já suporta filtros, ordenação, edição, eliminação, pagamentos, reversão do último pagamento e recorrências. Contas suportam transferências; créditos e poupanças suportam movimentos através dos serviços V2. Permanecem pendentes a equivalência integral de todos os fluxos V1, detalhes/históricos por área, validação com backup pessoal e limpeza final do legado. Nenhum dado pessoal foi alterado.
## Continuação da Fase 4 — repositórios das restantes áreas

- [x] Adicionar `SpendAccountV2Repository` com consultas limitadas de contas e lookup por ID.
- [x] Adicionar `CreditAccountV2Repository` com contas e movimentos filtrados por `creditAccountID`.
- [x] Adicionar `SavingAccountV2Repository` com contas e movimentos filtrados por `savingAccountID`.
- [x] Adicionar `PlanningV2Repository` com planeamentos, itens e movimentos filtrados por `planningID`.
- [x] Expor os repositórios no `DatabaseV2RepositoryContext` e na fachada `SpendWiseV2Services`.
- [x] Criar teste de escopo e limites: `DatabaseV2AreaRepositoryTests`.
- [x] Validar que as áreas usam saldos persistidos, históricos reconciliáveis e auditoria através dos serviços V2 existentes.
- [x] Ligar criação, transferências e movimentos de crédito/poupança às views V2.
- [x] Ligar movimentos e fecho dos planeamentos às operações V2.
- [~] Ligar detalhes, históricos e edição avançada das restantes áreas.
- [ ] Substituir progressivamente os pontos V1 depois de validação funcional equivalente.

Validação desta etapa: build com `buildForTesting` passou em 11,917 s; cinco testes direcionados passaram, incluindo o novo teste de repositórios e os testes de pagamentos, conta corrente, ativos e planeamentos. A suite completa continua não sendo declarada como aprovada; os benchmarks V1 pesados não foram repetidos por decisão de escopo.
## Integração funcional V2

- [x] Alterar o arranque normal para o store persistente V2 isolado.
- [x] Retirar `ContentView` e `PlanningViews` V1 do fluxo normal da aplicação.
- [x] Criar raiz V2 com conta corrente, contas, créditos, poupanças e planeamentos.
- [x] Ligar criação de movimentos, pagamentos parciais/totais, saldos persistidos, resumos e recorrências aos serviços V2.
- [x] Implementar exportação e importação do envelope nativo V2.
- [x] Detetar backups V1 e encaminhar a conversão para o serviço de restore, sem abrir o store V1 no arranque.
- [x] Validar build e oito testes direcionados, incluindo round-trip do backup V2.
- [x] Adicionar filtros, ordenação, edição, eliminação e reversão de pagamento à conta corrente V2.
- [x] Adicionar gestão básica de recorrências e exclusão/desativação pela interface V2.
- [x] Adicionar transferências e movimentos de crédito/poupança pela interface V2.
- [x] Adicionar movimentos e fecho de planeamentos pela interface V2.
- [ ] Adicionar históricos/detalhes e edição avançada das restantes áreas.
- [x] Reestruturar a conta corrente V2 com cabeçalho mensal, cartões de resumo, vista de lista e calendário.
- [x] Adicionar filtros de pagamento/recebimento, categoria, texto livre e aplicação opcional aos cartões.
- [x] Adicionar ações rápidas separadas para despesa, rendimento e recorrência.
- [x] Adaptar créditos, poupanças e planeamentos para cartões V2 com ações contextuais.
- [x] Adicionar análise anual inicial baseada em `MonthlySummaryV2` persistido.
- [x] Adicionar edição das configurações de recorrência pela UI V2.
- [~] Reproduzir integralmente os componentes visuais V1, ações rápidas e editores avançados.
- [ ] Completar cobertura de todos os campos históricos específicos dos domínios V1 no relatório de conversão, incluindo configurações fora do JSON.
- [ ] Executar validação com uma cópia real do backup pessoal V1 e comparar saldos/resultados antes de considerar a conversão concluída.

O store V1 não foi apagado nem modificado. A migração automática V1 permanece desativada.
## Integração na aplicação original

- [x] Identificado o commit original estável de `main`: `81acf34` (`Confirm zero balance before onboarding completion`).
- [x] Identificada a branch V2 atual: `refactor/database-v2` em `eb156bf` (`Implement database V2 services and migration support`).
- [x] Criada a branch `refactor/v2-original-ui` a partir do commit original, num worktree separado.
- [x] Preservadas as alterações locais não guardadas da branch V2; não foi feito reset, merge ou push.
- [x] Transferidos seletivamente os contratos, modelos, schema, serviços, repositórios, testes e documentação V2.
- [ ] Integrar os ficheiros V2 no target Xcode da nova branch através do Xcode, sem editar diretamente o `.pbxproj`.
- [ ] Validar a build original da nova branch no Xcode.
- [ ] Adaptar progressivamente os componentes originais, começando pelo onboarding e conta corrente.

A nova branch não usa `SpendWiseV2RootView` como interface principal. Esse ficheiro não foi transferido para o fluxo final. A matriz integral de equivalência está em `docs/DATABASE_V2_UI_PARITY.md`.
