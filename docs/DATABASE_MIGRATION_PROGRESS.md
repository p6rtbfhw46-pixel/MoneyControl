# SpendWise — Progresso da migração V2

Atualização de 12 de dezembro de 2026. A aplicação usa ContentView e SpendWiseSchemaV2. O utilizador optou por uma instalação nova no iPhone. A conversão de backups antigos foi retirada, assim como os testes e os rascunhos exclusivos dessa conversão. Os 11 testes do restauro nativo V2 passaram. A evolução histórica abaixo inclui decisões entretanto substituídas. O estado atual consta de DATABASE_VALIDATION_REPORT.md.

## Correção de estado herdado

Registos anteriores provenientes da branch experimental afirmavam que o arranque
normal usava `SpendWiseV2RootView` e que `ContentView`/`PlanningViews` V1 tinham
sido retirados. Isso não corresponde ao código desta branch e não deve ser usado
como evidência. Nesta branch esses itens são trabalho experimental disponível
para referência, não integração concluída. A partir deste ponto, só estados
`IMPLEMENTADO`, `TESTADO` ou `VALIDADO` com evidência desta branch podem ser
marcados como concluídos.

## Ponto de continuidade atual

- [x] Confirmar branch `refactor/v2-original-ui` e worktree limpo antes da missão.
- [x] Transferir componentes V2, testes e documentação sem alterar `main` ou `refactor/database-v2`.
- [ ] Confirmar membros dos targets Xcode através das ferramentas do Xcode.
- [ ] Executar build base da aplicação original nesta branch.
- [ ] Integrar schema/store V2 isolado sem alterar ainda o arranque normal.
- [ ] Adaptar progressivamente os componentes originais, começando pelo onboarding e conta corrente.
- [ ] Executar testes direcionados e atualizar esta matriz com resultados reais.
- [ ] Só depois de todas as views alcançáveis usarem V2, trocar o arranque e remover dependências V1 do fluxo normal.

## Execução autónoma — 2026-12-06

- [x] Corrigir `AGENTS.md` e a documentação para distinguir transferência,
  integração, testes e validação; remover o estado incorreto herdado da branch
  experimental que afirmava usar `SpendWiseV2RootView` no arranque.
- [x] Confirmar pelo Xcode três targets (`MoneyControl`, `MoneyControlTests`,
  `MoneyControlUITests`) e os schemes `MoneyControl`/`MoneyControl Full Tests`.
- [x] Remover através do Xcode uma referência órfã a
  `InitialSetupWizardView.swift`, que impedia o build antes da compilação Swift.
- [x] Adicionar ao target `MoneyControl`, através das ferramentas do Xcode, os
  modelos, schema, dinheiro, repositórios e serviços V2 que estavam fora do
  target. Não foi editado diretamente o `.pbxproj`.
- [x] Build da aplicação: passou em 11,533 s, sem erros.
- [x] Build-for-testing após a integração dos ficheiros nos targets: passou em
  1,005 s, sem erros.
- [x] Suite unitária direcionada sem os quatro benchmarks V1: 59/59 passaram.
  Inclui testes V2 de store persistente, reposição de saldos, recorrências,
  pagamentos, transferências, auditoria, backups e drafts de conversão.
- [x] Teste UI baseline `MoneyControlUITests/testLaunchesMainInterface()`: 1/1
  passou; a aplicação original ainda arranca com `ContentView` e schema V1.
- [x] Corrigir o fixture do benchmark V1 para construir diretamente o conjunto
  de modelos legado, porque `SpendWiseSchemaV1`/`SpendWiseMigrationPlan` não
  existem nesta branch. Isto é apenas código de teste e não altera produção.
- [ ] Integrar o onboarding original com V2 sem tornar V1 uma camada permanente.
- [ ] Adaptar a conta corrente original, mantendo os componentes visuais e
  substituindo queries, leituras e escritas por snapshots/serviços V2.

### Limitações e artefactos a resolver

O Xcode gerou cópias de fontes V2 dentro do grupo `MoneyControl` para as tornar
compiláveis no target; a organização final deve consolidar a origem desses
ficheiros e eliminar duplicação antes do commit. A suite completa ainda não foi
executada com UI e benchmarks; os 59 testes unitários e o teste UI indicado acima
são os únicos resultados desta sessão. Nenhum dado pessoal foi acedido.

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

- [ ] Alterar o arranque normal para o store persistente V2 isolado.
- [ ] Retirar dependências V1 do fluxo normal, preservando a UI original.
- [ ] Ligar onboarding, conta corrente, gestão, créditos, poupanças e planeamentos originais aos serviços V2.
- [ ] Implementar e validar exportação/importação nativas V2 no fluxo original.
- [ ] Detetar backups V1 apenas em restore explícito, sem abrir a store V1 no arranque.
- [ ] Validar build e testes desta branch após inclusão dos ficheiros nos targets.
- [ ] Validar filtros, ordenação, edição, eliminação, pagamentos e reversões na UI original.
- [ ] Validar recorrências, transferências, créditos, poupanças e planeamentos na UI original.
- [ ] Adicionar históricos/detalhes e edição avançada das restantes áreas.
- [ ] Preservar e integrar o cabeçalho mensal, cartões, lista, calendário e ações rápidas originais.
- [ ] Integrar filtros, análises, gráficos e insights originais com leituras V2 limitadas.
- [ ] Adaptar créditos, poupanças e planeamentos sem substituir os cartões originais.
- [ ] Reproduzir integralmente os componentes visuais V1, ações rápidas e editores avançados.
- [ ] Completar cobertura de todos os campos históricos específicos dos domínios V1 no relatório de conversão, incluindo configurações fora do JSON.
- [ ] Executar validação com uma cópia real do backup pessoal V1 e comparar saldos/resultados antes de considerar a conversão concluída.

O store V1 não foi apagado nem modificado. A migração automática V1 permanece desativada.
## Integração na aplicação original

### Conversão da Conta Corrente — 2026-12-09

- O fluxo normal da Conta Corrente continua a usar apenas o container e
  serviços V2.
- A lista V2 recebeu os dados de recorrência necessários para agrupar os
  cards como a UI original e deixou de depender do título para filtrar tipos
  de despesa.
- O editor de pagamento V2 foi alinhado com o `PaymentAmountPicker` da `main`:
  valor novo a zero, conta e ações rápidas recolhíveis, pagamento integral,
  fecho pelo valor consumido e histórico/reversão.
- Build-for-testing aprovado e 8 testes direcionados aprovados em 2026-12-09.
- A validação visual final da Conta Corrente permanece pendente até os
  metadados V2 de marca e ligações de domínio serem expostos no read model.

- [x] Identificado o commit original estável de `main`: `81acf34` (`Confirm zero balance before onboarding completion`).
- [x] Identificada a branch V2 atual: `refactor/database-v2` em `eb156bf` (`Implement database V2 services and migration support`).
- [x] Criada a branch `refactor/v2-original-ui` a partir do commit original, num worktree separado.
- [x] Preservadas as alterações locais não guardadas da branch V2; não foi feito reset, merge ou push.
- [x] Transferidos seletivamente os contratos, modelos, schema, serviços, repositórios, testes e documentação V2.
- [ ] Integrar os ficheiros V2 no target Xcode da nova branch através do Xcode, sem editar diretamente o `.pbxproj`.
- [ ] Validar a build original da nova branch no Xcode.
- [ ] Adaptar progressivamente os componentes originais, começando pelo onboarding e conta corrente.

A nova branch não deve usar `SpendWiseV2RootView` como interface principal. A matriz integral de equivalência está em `docs/DATABASE_V2_UI_PARITY.md`; todas as linhas continuam pendentes até existir evidência de integração e validação no fluxo original.

## Registo de execução — 2026-12-06 (continuação)

- [x] Confirmado que o worktree continua na branch `refactor/v2-original-ui`; `main` e `refactor/database-v2` não foram alteradas.
- [x] Removida novamente uma referência de projeto obsoleta a `InitialSetupWizardView.swift`, que reapareceu durante a atualização do projeto Xcode. A remoção foi feita pelo Xcode, sem editar `.pbxproj` diretamente.
- [x] `SpendAccountV2` passou a preservar `isPrimary`, necessário para equivalência semântica com a conta principal do onboarding original.
- [x] Criado `SpendAccountV2Service.createInitialPrimaryAccountIfNeeded(...)`: converte o valor recebido para `Int64`, cria a conta inicial uma única vez, preserva o saldo numa repetição e executa um único `save()`.
- [x] Criado `SpendAccountV2ServiceTests.initialAccountIsCreatedInMinorUnitsAndRepeatedOnboardingIsIdempotent`: 1/1 passou em store V2 em memória.
- [x] Build de desenvolvimento/testes após a alteração: passou (8,809 s).
- [x] Suite unitária normal da branch: 63/63 testes passaram; os quatro benchmarks V1 continuam excluídos da suite normal por serem um cenário separado.
- [x] `MonthlyTransactionServiceV2.create(...)` passou a criar movimentos materializados apenas para períodos existentes, com identidade de ocorrência idempotente, montantes em unidades mínimas e reconstrução atómica do resumo.
- [x] Criado `DatabaseV2TransactionServiceTests.createIsIdempotentAndRebuildsPersistedSummary`: 1/1 passou; o segundo pedido com a mesma identidade não duplicou o movimento nem alterou o total persistido.
- [x] Build-for-testing após a operação de criação V2: passou (7,277 s).
- [x] Corrigida a atomicidade de `RecurringTransactionServiceV2`: criação/edição gera a janela corrente e os 12 meses seguintes no mesmo contexto, com apenas um `save()`; falhas fazem rollback.
- [x] Criado `DatabaseV2RecurringTransactionServiceTests.createPersistsRecurringDefinitionAndItsMaterializedWindowTogether`: 1/1 passou, confirmando definição, marcador e 13 ocorrências persistidos juntos.
- [x] Build-for-testing após a correção de recorrências: passou (1,351 s).
- [x] `CurrentAccountV2Repository` e `CurrentAccountV2ViewModel` passaram a aceitar filtros de tipo/estado aplicados no `FetchDescriptor` antes da paginação.
- [x] Teste `repositoryAppliesKindAndStatusBeforePagination`: passou; a suite normal subsequente passou 63/63.
- [x] Build-for-testing após os filtros da conta corrente: passou (5,644 s).
- [x] `CurrentAccountV2Snapshot` passou a expor `matchingTransactionCount`, calculado com `fetchCount` usando o mesmo predicate dos filtros e independente do limite da página.
- [x] Os testes da conta corrente confirmaram simultaneamente a página limitada e a contagem total filtrada; suite normal: 63/63 passaram.
- [x] Build-for-testing após a contagem independente da paginação: passou (5,641 s).

## Registo de execução — preparação segura da integração da UI original

- [x] `SpendWiseSchemaV2` e `SpendWiseV2ProductionContainer` foram adicionados como contrato explícito do container final, sem ativar ainda o arranque normal.
- [x] `SpendAccountV2Service` continua testado para receber o saldo decimal do onboarding e persistir `Int64` idempotentemente quando o container V2 for ativado.
- [x] A tentativa de ligar diretamente o onboarding ao serviço V2 foi revertida nesta etapa porque o container ativo ainda é V1; não foi deixada uma view alcançável a escrever num schema não registado.
- [x] Build-for-testing após a preparação: passou (9,163 s).
- [x] Testes direcionados: `SpendAccountV2ServiceTests` e `DatabaseV2SchemaTests` passaram (2/2).

Limite desta etapa: `MoneyControlApp.swift`, `OnboardingView.swift`, `ContentView.swift` e `PlanningViews.swift` ainda têm dependências V1 alcançáveis. O container V2 de produção permanece preparado mas não ativo até essas dependências serem removidas; nenhum fluxo V1 foi mascarado por uma camada de compatibilidade permanente.

- [x] Corrigido o texto de `V2BackupRestoreScreen` para não declarar falsamente que o fluxo normal já usa V2; o ecrã permanece disponível apenas para integração no fluxo V2.
- [x] Build-for-testing após a correção: passou (5,038 s).

## Registo de execução — bloco de apresentação da conta corrente V2

- [x] Criado `CurrentAccountV2DisplayState`/`CurrentAccountV2DisplayRow` para converter snapshots V2 em dados de apresentação sem cálculos financeiros durante a renderização.
- [x] A conversão usa `Decimal` a partir de unidades mínimas e preserva `matchingTransactionCount`, independente da paginação.
- [x] Criado teste `CurrentAccountV2PresentationTests.presentationConvertsMinorUnitsAndKeepsTotalCount`: 1/1 passou.
- [x] Build-for-testing do bloco: passou (3,854 s).
- [x] Ligar este estado ao ciclo de vida da `ContentView`; as entidades V1 e escritas V1 restantes estão documentadas como bloqueio de ativação integral.
- [x] `CurrentAccountV2ViewModel` passou a expor `presentation` diretamente, mantendo snapshot bruto para operações técnicas e estado DTO para a UI.
- [x] Testes do ViewModel e da apresentação: 2/2 passaram após a integração.
- [x] Build-for-testing da integração: passou (5,302 s).
- [x] Adicionados `CurrentAccountV2DisplayAccount` e `CurrentAccountV2SummaryBar`, reutilizando os cartões visuais originais com dados de apresentação V2.
- [x] O novo resumo V2 usa saldos persistidos e `MonthlySummaryV2`, sem `@Query` ou cálculos financeiros V1.
- [x] Build do bloco visual V2: passou (10,998 s); testes direcionados: 2/2 passaram.
- [x] Substituir a fonte primária do `ContentView` pelo `CurrentAccountV2SummaryBar` quando a leitura V2 está disponível; o `CurrentAccountLiveSummaryBar` permanece apenas como fallback transitório enquanto o container ativo ainda é V1.

## Registo de execução — ciclo de vida e comando de pagamento da conta corrente V2

- [x] `ContentView` passou a manter `CurrentAccountV2ViewModel` no estado observado e a recarregá-lo quando muda o período selecionado.
- [x] `CurrentAccountV2SummaryBar` passou a ser a primeira fonte de apresentação quando existe uma leitura V2 válida, preservando os cartões visuais originais.
- [x] `CurrentAccountV2ViewModel` passou a expor `recordPayment(...)`, encaminhando pagamentos para `PaymentServiceV2` com `operationID`, `effectID`, saldos e resumo persistido em operação atómica.
- [x] `ContentView.addPaymentAmount` tenta o comando V2 antes de qualquer escrita V1 quando a transação e a conta têm identidades V2 correspondentes.
- [x] Build-for-testing: passou (9,036 s); testes direcionados da apresentação/ViewModel: 2/2 passaram.
- [ ] A substituição integral ainda está bloqueada pela store ativa V1: existem queries e escritas V1 alcançáveis em `ContentView` e nos editores. O resumo e o comando V2 têm fallback transitório para preservar a instalação atual; não declarar a conta corrente integralmente V2 até essas dependências serem removidas e o container V2 poder ser ativado.

## Registo de execução — onboarding, contas e transferências

- [x] `OnboardingView` tenta primeiro `SpendAccountV2Service.createInitialPrimaryAccountIfNeeded`, preservando a conversão monetária para unidades mínimas e a idempotência.
- [x] `AccountEditorView` encaminha novas contas para `SpendAccountV2Service` quando o container ativo disponibiliza V2.
- [x] `AccountTransferEditorView` encaminha transferências para `TransferServiceV2`, com operação idempotente, dois efeitos e atualização atómica dos saldos.
- [x] Build-for-testing após este bloco: passou (5,305 s).
- [x] Teste direcionado `SpendAccountV2ServiceTests.initialAccountIsCreatedInMinorUnitsAndRepeatedOnboardingIsIdempotent`: passou (1/1).
- [ ] As views ainda possuem `@Query` e modelos V1 para o fallback de transição; a ativação do container V2 continua dependente da migração dos editores e das restantes áreas.

- [x] `PlanningManagementView` encaminha a criação de novos planeamentos para `PlanningServiceV2`, persistindo o orçamento em unidades mínimas e mantendo a apresentação original.
- [x] Build-for-testing após o encaminhamento de planeamentos: passou (5,729 s).

## Registo de execução — comandos restantes da conta corrente

- [x] `CurrentAccountV2ViewModel` passou a suportar reversão do último pagamento, eliminação de transação e exclusão de ocorrência recorrente através dos serviços V2.
- [x] `ContentView` encaminha reversões, eliminações e exclusões para esses comandos quando a linha apresentada possui uma identidade V2 válida.
- [x] Build-for-testing após os comandos: passou (9,747 s).
- [ ] Os editores de transações, créditos, poupanças, análises e definições ainda contêm dependências V1 diretas; estes comandos só são usados quando o contexto V2 está efetivamente disponível.

## Registo de execução — criação de transações originais

- [x] `TransactionEditor` encaminha novas transações simples de despesa/rendimento para `MonthlyTransactionServiceV2`, criando o período V2 e persistindo o montante em unidades mínimas.
- [x] A interface, validações e mensagens originais foram preservadas; edições, recorrências avançadas e fluxos de pagamento continuam a exigir migração adicional.
- [x] Build-for-testing após o editor: passou (11,402 s).

## Registo de execução — contas de crédito e poupança

- [x] Criado `AssetAccountServiceV2` para criar contas de crédito e poupança com saldo inicial em `Int64`, movimento de abertura, auditoria e uma única gravação atómica.
- [x] `CreditViews` e `SavingsViews` encaminham a criação de novas contas para o serviço V2 quando o schema V2 está ativo.
- [x] Teste `DatabaseV2AssetAccountServiceTests.openingBalancesArePersistedWithMovementsAndAudit`: passou (1/1).
- [x] Build-for-testing do bloco: passou (8,642 s).
- [ ] Edição, históricos, movimentos posteriores e listagens destas áreas ainda dependem de modelos V1 e requerem migração adicional.

## Registo de execução — ViewModels V2 das áreas de gestão

- [x] Criado `ManagementV2ViewModels.swift` com `AccountsV2ViewModel`, `CreditAccountsV2ViewModel`, `SavingAccountsV2ViewModel` e `PlanningV2ViewModel`.
- [x] Os ViewModels usam exclusivamente os repositórios V2 correspondentes, carregam conjuntos limitados e expõem DTOs de apresentação com valores monetários em unidades mínimas.
- [x] `AccountsSettingsView`, `CreditsSettingsView`, `SavingsSettingsView` e `PlanningManagementView` passaram a criar e recarregar os respetivos ViewModels no ciclo de vida SwiftUI.
- [x] A conta corrente mantém a prioridade V2 já integrada; as áreas de gestão mantêm os cartões originais enquanto o container ativo for V1.
- [x] Build-for-testing após a ligação dos ViewModels: passou (10,611 s).
- [x] Após remover um teste experimental que não tinha target membership das entidades V2, o build-for-testing voltou a passar (115,074 s; o Xcode aguardou a execução de testes anterior terminar).
- [ ] A execução integral de testes iniciada pelo Xcode ficou presa nos testes/benchmarks existentes; foi interrompida pelo limite operacional. Não é considerada aprovação da suite.
- [ ] A substituição visual completa das listagens e detalhes ainda depende da ativação do container V2; não foi introduzido fallback V1 dentro dos repositórios V2.

## Registo de execução — resumo de análises V2

- [x] Criado `AnalyticsV2ViewModel`, apoiado pelos repositórios V2 de contas, poupanças e créditos.
- [x] O resumo V2 calcula net worth, saldo de contas, poupanças e dívida a partir dos saldos persistidos, sem carregar movimentos históricos.
- [x] `ContentView` cria o ViewModel no ciclo de vida da view e usa os valores V2 como fonte primária do cartão de análises, mantendo o cálculo original apenas como fallback transitório.
- [x] Build-for-testing após a integração do resumo de análises: passou (94,210 s; o Xcode aguardou a execução de testes anterior terminar).
- [ ] Gráficos, análises mensais/anuais, insights e histórico ainda precisam de DTOs V2 específicos por período; o cartão de resumo não representa a migração integral da área.

## Regra de produção V2-only e restore compatível

- [x] Adicionado `SpendWiseBackupKind` e `detectBackupKind(_:)` ao serviço de backup.
- [x] O restore distingue explicitamente envelopes V2 válidos de backups V1 legados antes de alterar o contexto.
- [x] Backups V1 continuam a ser aceites apenas no restore e passam pelo conversor `importLegacyData`, criando entidades V2; não existe migração V1 automática no arranque.
- [x] A mensagem de `V2BackupRestoreScreen` documenta que o fluxo normal usa V2 e que V1 só é interpretado durante restore.
- [x] Build-for-testing após a alteração do restore: passou (232,752 s).
- [ ] A remoção física dos modelos V1 do target só pode ocorrer depois de todas as queries e escritas V1 alcançáveis terem sido substituídas; apagar esses ficheiros agora quebraria a interface original e o build.

## Registo de execução — remoção do fallback visual V1 da conta corrente

- [x] `ContentView.summaryBar` deixou de instanciar `CurrentAccountLiveSummaryBar`.
- [x] Tanto o estado carregado como o estado de carregamento usam `CurrentAccountV2SummaryBar`, preservando cartões, espaçamento e ações originais.
- [x] Build-for-testing após a remoção do fallback visual: passou (75,162 s).
- [ ] `CurrentAccountLiveSummaryBar` ainda está no ficheiro legado para remoção posterior, mas já não é alcançável pela navegação principal.

## Registo de execução — remoção do componente legado da conta corrente

- [x] Removido integralmente `CurrentAccountLiveSummaryBar`, que já não era alcançável pela `ContentView`.
- [x] Eliminadas as cinco queries V1 e os cálculos de saldo/histórico associados a esse componente.
- [x] A apresentação da conta corrente continua a usar `CurrentAccountV2SummaryBar`, sem alteração da estrutura visual original.
- [x] Auditoria de `@Query`: 126 ocorrências restantes, agora concentradas em `ContentView`, onboarding, editores e áreas de gestão ainda dependentes do container V1.
- [x] Build-for-testing: passou (374,322 s); sem erros.
- [ ] O container ativo continua V1 até as 126 queries e escritas alcançáveis restantes serem substituídas por repositórios/ViewModels V2.

## Registo de execução — onboarding V2-only

- [x] Removida a query V1 de `OnboardingView`.
- [x] Removido o fallback de criação de `SpendAccount`; a conclusão do onboarding usa exclusivamente `SpendAccountV2Service`.
- [x] Mantida a interface original, validação do saldo, confirmação de saldo zero e conversão para unidades mínimas.
- [x] Auditoria de `@Query`: 125 ocorrências restantes em sete áreas.
- [x] Build-for-testing: passou (73,576 s); sem erros.
- [ ] A ativação do container V2 continua pendente até as restantes views V1 alcançáveis serem convertidas.

## Registo de execução — preparação do schema V2 de produção

- [x] Adicionado no `MoneyControlApp` o schema V2 completo, com os 17 modelos V2 obrigatórios, isolado da criação do container atualmente ativo.
- [x] A função de preparação não altera a store existente nem executa migração automática.
- [ ] A ativação permanece deliberadamente bloqueada enquanto `ContentView`, `SettingsEditor`, `TransactionEditor`, contas, créditos, poupanças e planeamentos mantiverem queries/escritas V1 alcançáveis.

## Registo de execução — limpeza de queries mortas no ContentView

- [x] Confirmado o inventário de 13 queries V1 no `ContentView` e auditadas as suas utilizações.
- [x] Removida a query `planningMovements`, que só estava declarada e não era lida por nenhum fluxo da view.
- [x] Não foram removidas queries ainda usadas por análises, filtros, ações, notificações ou compatibilidade de transição.
- [x] Auditoria global de `@Query`: 124 ocorrências restantes.
- [x] Build principal: passou (10,940 s); sem erros.
- [ ] As restantes queries do `ContentView` continuam dependentes de DTOs V2 para análises, filtros e ações; a view ainda não pode operar com o schema V2-only.

## Registo de execução — repositório V2 para histórico de auditoria

- [x] Criado `AuditHistoryV2Repository` com filtro por intervalo temporal, ordenação descendente e limite explícito.
- [x] O repositório devolve DTOs V2 com valores monetários em unidades mínimas e detalhes combinados, sem expor entidades SwiftData às views.
- [x] Ficheiro adicionado automaticamente ao target Xcode.
- [x] Build principal: passou (7,371 s); sem erros.
- [ ] A ligação ao histórico visual do `ContentView` ainda requer substituir a query `AuditLogEntry` e validar o fallback visual com a store V2 ativa.

## Registo de execução — histórico analítico ligado a V2

- [x] `ContentView` passou a carregar o histórico analítico através de `AuditHistoryV2Repository`, por intervalo temporal e com limite.
- [x] Removida a query V1 `auditLogEntries` do `ContentView`.
- [x] Preservados os DTOs e a apresentação original do histórico, incluindo ação, ícone, cor, valor e saldo contextual.
- [x] O carregamento é refeito quando muda o intervalo/mês do histórico.
- [x] Auditoria global de `@Query`: 123 ocorrências restantes.
- [x] Build principal: passou (10,333 s); sem erros.
- [ ] O restante `ContentView` ainda usa queries V1 para movimentos, pagamentos, filtros, calendário, notificações e atalhos.

## Registo de execução — filtros da conta corrente encaminhados para V2

- [x] Os estados existentes de filtro de despesas/receitas passaram a produzir `kind` e `status` para o reload V2.
- [x] A assinatura de reload inclui período e filtros, evitando leituras V2 obsoletas quando o utilizador altera o filtro.
- [x] A ordenação, os controlos e a apresentação originais permaneceram inalterados.
- [x] Build principal após correção sintática: passou (9,988 s); sem erros.
- [ ] A `MonthPage` e o calendário ainda recebem entidades V1; a substituição da lista visual e das ações requer DTOs V2 completos para edição, pagamentos e recorrências.

## Registo de execução — contrato de apresentação V2 para a lista mensal

- [x] Confirmada a dependência estrutural de `MonthPage` em `MoneyTransaction`, `ExpensePayment`, `PaymentHistoryEntry`, `RecurrenceExclusion`, `CreditAccount` e `SavingAccount` V1.
- [x] Expandido `CurrentAccountV2DisplayRow` com estados de apresentação (`isIncome`, `isPaidOrReceived`, `isPending`) e valor assinado, sem criar entidades V1 de compatibilidade.
- [x] Acrescentados testes de conversão e de estados pendente/pago para o contrato V2.
- [x] Build-for-testing: passou (11,205 s); sem erros.
- [ ] Falta a extensão de `MonthPage`/calendário para consumir estes DTOs e comandos V2 diretamente; o caminho V1 permanece ativo até essa adaptação visual e comportamental ser concluída.

## Registo de execução — correção de identificadores das contas V2

- [x] Corrigida a interpolação dos `operationID` e `effectID` de abertura em `AssetAccountServiceV2` para créditos e poupanças.
- [x] Corrigida a assinatura de atualização do histórico analítico em `ContentView`, que estava a usar os valores temporais como texto literal.
- [x] Procurados padrões semelhantes nos ficheiros V2; os restantes resultados encontrados são valores intencionais de testes/UI.
- [x] Build-for-testing: passou (9,625 s); sem erros.
- [x] Os dois testes de apresentação V2 foram executados posteriormente: ambos passaram.

## Registo de execução — auditoria da área de contas

- [x] Confirmado que `AccountsSettingsView` já instancia `AccountsV2ViewModel` para o total apresentado.
- [x] Identificadas as dependências ainda inseparáveis da UI original: lista/seleção de `SpendAccount`, movimentos V1, detalhe da conta, editor, transferências e auditoria V1.
- [x] Não substituída apenas a lista por dados V2, evitando perder edição, seleção, transferências ou ações contextuais originais.
- [ ] Falta o DTO V2 completo de linha/detalhe e os comandos V2 correspondentes antes de remover as queries V1 desta área.

## Registo de execução — correção de idempotência das transferências V2

- [x] Corrigidos os `debitEffectID` e `creditEffectID` em `TransferServiceV2` para interpolar o `operationID` real.
- [x] Mantida a deteção de operação parcial e a proteção contra repetição da mesma transferência.
- [x] Build-for-testing: passou (5,407 s); sem erros.
- [x] `DatabaseV2TransferServiceTests.transferUsesSharedOperationIDAndTwoEffectsIdempotently()` passou.

## Macrobloco transversal — restore compatível V1/V2 isolado

- Estado de implementação: **IMPLEMENTADO**.
- `detectBackupKind` continua a ser o único ponto que interpreta envelopes V1 legados; o fluxo normal da aplicação não executa conversão automática.
- O restore V2 e o restore V1 agora fazem rollback do `ModelContext` quando a importação falha, evitando deixar eliminações/inserções parciais pendentes.
- Adicionado teste que confirma que um registo V2 inválido não substitui a store existente.
- Build-for-testing: passou (6,368 s); sem erros.
- Estado de testes de execução: **PENDENTE/BLOQUEADO**; o Xcode mantém outra execução ativa e não aceitou os testes específicos.

## Registo de execução — auditoria adicional dos identificadores V2

- [x] Auditados os serviços de transações, pagamentos, recorrências, transferências e backup para padrões de identificadores construídos como texto literal.
- [x] Não foram encontrados outros `operationID`/`effectID` literais nos serviços V2 após as correções anteriores.
- [x] O build-for-testing continua limpo após a auditoria (último build: 5,407 s).
- [ ] A execução dos testes específicos permanece pendente enquanto o Xcode reportar outra execução ativa.

## Macrobloco transversal — identificadores e idempotência financeira V2

- Estado de implementação: **IMPLEMENTADO**.
- Estado de validação: **VALIDADO**.
- Serviços abrangidos: `AssetAccountServiceV2`, `TransferServiceV2`, `MonthlyTransactionServiceV2`, `DatabaseV2PaymentService` e restore V2.
- Garantias verificadas por inspeção: identificadores compostos usam valores reais, transferências usam dois efeitos partilhando o mesmo `operationID`, e operações repetidas são detetadas pelos efeitos persistidos.
- Testes reforçados: `DatabaseV2TransferServiceTests` e `DatabaseV2AssetAccountServiceTests` agora verificam também os `effectID`/`operationID` exatos.
- Build-for-testing: passou (1,784 s); sem erros.
- Testes executados posteriormente: transferência, abertura de ativos, apresentação V2 e rollback do restore — todos passaram.

## Macrobloco transversal — paginação da conta corrente V2

- Estado: **VALIDADO**.
- `CurrentAccountV2Repository` aplica filtros no predicate antes de `fetchLimit`/`fetchOffset`.
- `matchingTransactionCount` continua a ser calculado independentemente da página carregada.
- Reforçado o teste com duas receitas filtradas, `transactionLimit: 1` e `transactionOffset: 1`; a página devolve o segundo registo e o total continua 2.
- Build-for-testing: passou (7,820 s); sem erros.
- Teste executado: `CurrentAccountV2ViewModelTests.repositoryAppliesKindAndStatusBeforePagination()` — **1 passed, 0 failed**.

## Macrobloco transversal — apresentação e comandos V2 da conta corrente

- Estado: **VALIDADO**.
- DTOs de apresentação V2 cobrem conversão de unidades mínimas, valor assinado, receita, pago/recebido e pendente.
- Comandos de transferência e abertura de contas de ativos persistem identificadores idempotentes e auditoria.
- Restore inválido mantém a store existente através de rollback.
- Testes executados: 5 passed, 0 failed — apresentação V2 (2), transferência (1), ativos (1), rollback de restore (1).

## Macrobloco transversal — recorrências V2 materializadas

- Estado: **VALIDADO**.
- A geração cobre o mês atual e os 12 meses seguintes, criando períodos e resumos persistidos.
- A identidade estável impede duplicados em execuções repetidas.
- Exclusões persistidas impedem a regeneração da ocorrência excluída.
- A geração ocorre no serviço V2, fora da renderização das views.
- Testes executados: `monthlyRecurrenceMaterializesCurrentMonthAndTwelveFutureMonthsIdempotently()` e `exclusionsArePersistedAndPreventRegeneration()` — **2 passed, 0 failed**.

## Macrobloco transversal — planeamentos V2 e movimentos idempotentes

- Estado: **VALIDADO**.
- Movimentos de planeamento são persistidos com identidade operacional estável e não são duplicados em repetição.
- O fecho de planeamentos e as relações entre planeamento, itens, movimentos e auditoria foram validados.
- Conversão dos drafts de planeamento preserva relações e valores monetários em unidades mínimas.
- Testes executados: `planningMovementIsIdempotentAndPlanningCanClose()` e `planningAndAuditDraftsPreserveRelationshipsAndMoney()` — **2 passed, 0 failed**.

## Macrobloco transversal — resumos, reconciliação e persistência V2

- Estado: **VALIDADO**.
- Resumos persistidos distinguem valores projetados de valores reais/recebidos.
- O serviço de integridade deteta divergências e reconstrói o saldo persistido.
- A store V2 mantém dados após fechar/reabrir o container e as consultas permanecem limitadas ao período selecionado.
- Testes executados: `summarySeparatesProjectedAndActualValues()`, `integrityServiceDetectsAndRebuildsPersistedBalance()` e `persistentV2StoreSurvivesContainerReopenAndScopesCurrentAccountRead()` — **3 passed, 0 failed**.

## Macrobloco transversal — operações financeiras V2

- Estado: **VALIDADO**.
- Criação de transações idempotente e com reconstrução do resumo persistido.
- Pagamentos parciais atualizam saldo, valor pago, valor em falta e efeitos identificáveis por operação.
- Valores pagos são limitados ao montante previsto e a despesa não é encerrada prematuramente.
- Testes executados: criação idempotente, pagamento parcial V2, saldo/pagamento parcial da regra original e clamp do valor pago — **4 passed, 0 failed**.

## Macrobloco transversal — créditos, poupanças e históricos V2

- Estado: **VALIDADO**.
- Saldos de créditos e poupanças são derivados de movimentos persistidos e reconciliáveis.
- Saldos iniciais criam movimentos e eventos de auditoria identificáveis.
- Testes executados: `creditAndSavingBalancesUseReconciliableHistories()` e `openingBalancesArePersistedWithMovementsAndAudit()` — **2 passed, 0 failed**.

## Macrobloco transversal — schema, repositórios e dinheiro V2

- Estado: **VALIDADO**.
- Schema de preview cria períodos e resumos V2.
- Identidades de ocorrência permanecem estáveis perante alterações editáveis.
- Repositórios aplicam escopo por área/período e limites de leitura.
- Conversão de valores legados usa escala monetária explícita antes de persistir `Int64`.
- Testes executados: schema (2), repositórios V2 (2) e repositórios por área (1) — **5 passed, 0 failed**.

## Macrobloco transversal — backups, conversor V1→V2 e integridade

- Estado: **VALIDADO** para o fluxo isolado de desenvolvimento/restore.
- O backup V2 faz round-trip dos registos nucleares; o restore V1 continua confinado ao ponto de deteção/conversão e não é executado no arranque normal.
- O relatório de migração regista coleções legadas, checksums e diferenças financeiras, recusando aprovação quando a origem está incompleta.
- O conversor mantém drafts legados separados dos drafts V2 estáveis e bloqueia a importação incompleta sem apagar ou substituir a store existente.
- Testes executados: `v2BackupRoundTripPreservesCoreRecords()`, `reportCapturesAllLegacyCollectionsAndDoesNotApproveIncompleteImport()`, `reportRoundTripPreservesChecksumsAndFinancialDifferences()`, `incompleteSourceIsConvertedToDraftsButBlockedFromImport()` e `converterKeepsLegacyDomainDraftsAndStableV2DraftsSeparate()` — **5 passed, 0 failed**.
- Limitação mantida: a conversão de dados pessoais reais não foi executada nem será executada sem backup fornecido e autorização explícita.

## Macrobloco transversal — arranque, onboarding e drafts V2

- Estado de validação: **VALIDADO** para a criação inicial V2 e para o conversor isolado; a ativação do container de produção permanece dependente da remoção das queries V1 alcançáveis.
- `OnboardingView` já cria a conta inicial através de `SpendAccountV2Service`, em unidades monetárias mínimas, sem inserir entidades V1 nem executar fallback V1.
- Identidades estáveis, escala monetária explícita, dias de calendário inválidos e relações de planeamento/auditoria foram verificados nos drafts de conversão.
- Testes executados: `initialAccountIsCreatedInMinorUnitsAndRepeatedOnboardingIsIdempotent()`, `migrationPreservesStableIdentityAndConvertsLegacyMoney()`, `migrationClampsInvalidCalendarDaysWithoutChangingIdentity()` e `planningAndAuditDraftsPreserveRelationshipsAndMoney()` — **4 passed, 0 failed**.
- Pendente neste macrobloco: ligar a configuração do arranque ao container V2 depois de todas as views originais deixarem de consultar/escrever V1.

## Registo de continuidade — Conta Corrente e Definições

- Auditoria Xcode atualizada: existem **123** declarações `@Query` V1 alcançáveis em 7 ficheiros de UI (`ContentView`, `PlanningViews`, `SettingsEditor`, `TransactionEditor`, `AccountsViews`, `CreditViews` e `SavingsViews`).
- A Conta Corrente já usa o ViewModel/repositório V2 para o resumo, filtros e comandos novos, mas `MonthPage` ainda recebe entidades V1 para preservar os cartões, pagamentos, edição e calendário originais.
- `SettingsEditor` continua a usar entidades V1 para recorrências e o fluxo antigo de backup; o ecrã `V2BackupRestoreScreen` está separado e validado, mas não pode substituir o fluxo principal antes da ativação do container V2.
- Não foi feita uma remoção parcial destas queries: fazê-lo agora quebraria ações visuais alcançáveis ou tentaria inserir entidades V1 num store V2 inexistente.
- Próxima ação concreta: criar o DTO de ocorrência/calendário V2 e adaptar `MonthPage` mantendo os cartões e gestos originais; só depois remover as queries de conta corrente.

## Inventário global V1 — atualização da missão

- `@Query` V1 atual: **123**, distribuídas por `ContentView` (11), `PlanningViews` (20), `SettingsEditor` (21), `TransactionEditor` (9), `AccountsViews` (12), `CreditViews` (27) e `SavingsViews` (23).
- As escritas V1 permanecem principalmente em editores, ações de pagamento, transferências, gestão de créditos/poupanças, planeamentos e backup legado.
- O container de produção ainda regista 17 modelos V1; `makeV2Schema()` e `SpendWiseV2ProductionContainer` estão preparados, mas a ativação continua corretamente bloqueada até as views alcançáveis deixarem de referenciar V1.
- O primeiro bloco de migração global está concluído como inventário; o próximo bloco em implementação é `MonthPage`/calendário/cartões da Conta Corrente.

## Integração V2 — resumos da Gestão

- Estado: **IMPLEMENTADO / TESTADO**.
- `ContentView` passou a criar e atualizar `AccountsV2ViewModel`, `CreditAccountsV2ViewModel`, `SavingAccountsV2ViewModel` e `PlanningV2ViewModel` no ciclo de vida.
- Os cartões originais de Gestão usam os saldos/contagens V2 quando existem, mantendo fallback temporário apenas enquanto o container de produção ainda é V1.
- O layout, navegação e rotas originais não foram alterados.
- Build-for-testing: passou (10,636 s).
- Testes UI: arranque e abertura de Contas — **2 passed, 0 failed**.
- Pendente: migrar as páginas de detalhe/edição e remover os fallbacks V1 antes de ativar o schema V2.

## Decisão operacional — instalações novas V2

- Confirmado pelo utilizador: uma instalação nova pode começar de raiz; não é necessário migrar uma store V1 durante o arranque.
- O fluxo normal de uma instalação nova deve criar exclusivamente `SpendWiseSchemaV2` através de `SpendWiseV2ProductionContainer`.
- A leitura de V1 permanece permitida apenas no restore/conversor de backups antigos, isolada do ciclo normal da UI.
- Esta decisão elimina a necessidade de fallback de dados, mas não elimina a necessidade de converter as views: uma `@Query` V1 alcançável continua incompatível com um container que registe apenas modelos V2.
- Ativação do container V2: **PENDENTE**, condicionada à remoção das 123 queries e escritas V1 alcançáveis.

## Contrato V2 — metadados de Créditos e Poupanças

- Estado: **IMPLEMENTADO / TESTADO**.
- `CreditAccountV2` passou a preservar detalhes, tipo, limite em unidades mínimas e estado.
- `SavingAccountV2` passou a preservar detalhes, objetivo em unidades mínimas e estado.
- `ManagementV2AssetRow` e os ViewModels V2 expõem estes metadados para permitir reutilizar os cartões originais sem os simplificar.
- Build-for-testing: passou (9,253 s).
- Teste executado: `assetViewModelsPreserveOriginalPresentationMetadata()` — **1 passed, 0 failed**.
- Pendente: adaptar cartões, detalhes e editores originais para estes DTOs e serviços V2.

## Escritas V2 — edição de Créditos e Poupanças

- Estado: **IMPLEMENTADO / TESTADO**.
- `AssetAccountServiceV2` agora cria e atualiza metadados de créditos/poupanças, limites/objetivos e estados, sempre com `save()` atómico e auditoria V2.
- Corrigidas também as identidades de auditoria da criação inicial, que deixaram de ser texto literal e passaram a usar o `effectID` real.
- As atualizações repetidas com o mesmo `operationID` não duplicam o evento de auditoria.
- Build-for-testing: passou (9,615 s).
- Testes executados: criação de saldos iniciais e atualização idempotente — **2 passed, 0 failed**.

## Integração UI — editores de Créditos e Poupanças

- Estado: **IMPLEMENTADO PARCIAL / BUILD VALIDADO**.
- Os caminhos de edição dos editores originais tentam agora atualizar os modelos V2 através de `AssetAccountServiceV2`, preservando a apresentação e a validação existentes.
- A escrita V1 permanece apenas como fallback temporário enquanto o container ativo ainda regista V1; será removida quando os detalhes/listagens forem convertidos e o container V2 for ativado.
- Build-for-testing: passou (6,894 s).
- Pendente: migrar seleção/detalhe/históricos e eliminar o fallback V1 destes editores.

## Macrobloco UI — contrato V2 para calendário da Conta Corrente

- Estado: **IMPLEMENTADO / TESTADO**.
- Adicionado `CurrentAccountV2CalendarRow` e `CurrentAccountV2CalendarData.rowsByDay`, baseados em ocorrências V2 materializadas e independentes das entidades V1.
- O contrato preserva identidade, dia materializado, título, valor assinado, tipo e estado; a ordenação mantém receitas primeiro e depois valor/título.
- Ainda não foi ligada a grelha visual original porque `CurrentAccountCalendarGrid` e os seus popups recebem `MoneyTransaction` V1; a próxima etapa é adaptar esses componentes com o mesmo DTO sem alterar o layout.
- Build-for-testing: passou (9,606 s).
- Testes executados: calendário V2 e apresentação V2 — **3 passed, 0 failed**.

## Registo de validação — suite normal V2

- Executada a suite normal de `MoneyControlTests`, excluindo deliberadamente os quatro benchmarks V1 pesados.
- Resultado: **68 passed, 0 failed, 0 skipped**.
- O resultado inclui os contratos de apresentação/calendário V2, repositórios, operações financeiras, recorrências, planeamentos, backups, conversão e integridade.
- Os benchmarks V1 continuam separados e não são usados para declarar a performance V2.

## Registo de validação — UI original

- Testes UI executados: `testLaunchesMainInterface()` e `testOpensAccountsFromManagement()` — **2 passed, 0 failed**.
- A navegação original arrancou e abriu a área de Contas no simulador.
- Esta evidência confirma arranque/navegação, não equivalência visual completa nem migração V2 das queries ainda existentes.

## Contrato de apresentação V2 — Créditos e Poupanças

- Estado: **IMPLEMENTADO / TESTADO**.
- `AssetPresentationRepositoryV2` fornece DTOs completos para os detalhes originais: identidade, metadados, saldo persistido, limite/objetivo, estado e movimentos V2 limitados por conta.
- Os DTOs calculam variação, aumentos e pagamentos do mês atual a partir do histórico V2; movimentos de outras contas não entram no resultado.
- A leitura de detalhe usa busca por ID e histórico completo sem `fetchLimit`; os métodos limitados continuam reservados a listagens/consultas explicitamente paginadas, evitando perda silenciosa de registos.
- A camada não é usada durante a renderização enquanto os detalhes originais ainda dependem das ações de edição/pagamento V1; a próxima etapa é ligar estes DTOs aos detalhes preservando gráficos, filtros, popups e comandos.
- Build-for-testing: passou (4,207 s).
- Teste executado: `assetPresentationProvidesBalancesMonthTotalsAndScopedMovements()` — **1 passed, 0 failed**.

## Operações V2 — edição e remoção de movimentos de ativos

- Estado: **IMPLEMENTADO / TESTADO**.
- `AssetMovementServiceV2` suporta agora editar e remover movimentos de Créditos/Poupanças, recalculando o saldo persistido pela diferença do efeito anterior e mantendo auditoria V2.
- As operações são idempotentes por `operationID`, usam um único `save()` e fazem rollback em caso de falha.
- Teste executado: `movementEditsAndDeletesAdjustPersistedBalancesAtomically()` — **1 passed, 0 failed**.
- Pendente: substituir os comandos dos detalhes originais para chamarem estes serviços, mantendo os formulários, filtros, gráficos e popups existentes.

## Integração parcial dos editores de movimentos

- Estado: **IMPLEMENTADO PARCIAL / TESTADO**.
- Criações simples de movimentos nos editores originais de Créditos/Poupanças tentam agora persistir diretamente em V2, incluindo nota, data, moeda em unidades mínimas, auditoria e `operationID` estável.
- `CreditMovementV2` e `SavingMovementV2` passaram a persistir também a nota original, para que a migração dos cartões, popups e históricos não perca informação de apresentação.
- Pagamentos ligados a contas, transferências para rendimento e edições de entidades V1 continuam temporariamente no fluxo antigo até os detalhes e relações dessas áreas estarem convertidos.
- Build-for-testing: passou (6,006 s).
- Testes executados: movimentos V2 e apresentação de ativos — **3 passed, 0 failed**.

## Integração V2 — Contas e transferências

- Estado: **IMPLEMENTADO PARCIAL / TESTADO**.
- `SpendAccountV2` preserva agora nome, ícone, cor, moeda, escala e saldo em unidades mínimas.
- `SpendAccountV2Service` cria contas secundárias de forma independente e atualiza metadados/conta principal com auditoria idempotente.
- O editor original de Contas tenta criar e editar através do serviço V2; o layout e as validações originais permanecem intactos.
- Build-for-testing: passou (10,094 s).
- Teste executado: `accountEditorMetadataAndSecondaryAccountsArePersistedInV2()` — **1 passed, 0 failed**.
- Pendente: migrar a listagem/detalhe de Contas e os ajustes de saldo para DTOs V2 antes de remover as queries V1.

## ViewModel V2 do detalhe de Contas

- Estado: **IMPLEMENTADO / TESTADO**.
- `SpendAccountDetailV2ViewModel` lê a conta por ID, movimentos V2 completos, notas, relações, filtros mensais e totais positivos/negativos.
- Transferências V2 passam a preservar a nota original nos dois efeitos persistidos.
- Build-for-testing: passou (10,638 s).
- Teste executado: `accountDetailViewModelScopesV2MovementsAndTotals()` — **1 passed, 0 failed**.
- Pendente: ligar o cartão/detalhe original a este ViewModel e converter ajustes de saldo para operações V2.

## Ajustes de saldo V2

- Estado: **IMPLEMENTADO / TESTADO**.
- O formulário original de ajuste de saldo tenta agora usar `SpendAccountV2Service.adjustBalance`, persistindo diferença em unidades mínimas, movimento identificável, nota, saldo atualizado e auditoria.
- Repetições com o mesmo `operationID` não duplicam movimento nem auditoria; o fallback V1 permanece apenas para o container transitório.
- Build-for-testing: passou (6,005 s).
- Teste executado: `balanceAdjustmentUpdatesAccountAndIsIdempotent()` — **1 passed, 0 failed**.

## Ligação do detalhe original de Contas ao V2

- Estado: **IMPLEMENTADO PARCIAL / BUILD VALIDADO**.
- `AccountDetailView` cria `SpendAccountDetailV2ViewModel` no ciclo de vida e usa o saldo V2 persistido no cabeçalho e no cálculo do ajuste quando a conta existe no schema V2.
- Histórico visual, navegação e ações originais permanecem preservados enquanto os itens de histórico ainda são entidades V1.
- Build-for-testing: passou (5,979 s).
- Teste de suporte executado: `accountDetailViewModelScopesV2MovementsAndTotals()` — **1 passed, 0 failed**.

## Histórico visual de Contas com movimentos V2

- Estado: **IMPLEMENTADO PARCIAL / TESTADO**.
- O detalhe original apresenta movimentos V2 quando disponíveis, preservando o cartão, ícone, cor, data, nota, relação entre contas e valor formatado.
- O histórico V1 continua como fallback somente quando o detalhe ainda foi aberto através de uma entidade V1.
- Build-for-testing: passou (10,085 s).
- Teste UI executado: `testOpensAccountsFromManagement()` — **1 passed, 0 failed**.
- Pendente: tornar a navegação da listagem baseada em IDs V2 e migrar ações de histórico para comandos V2.

## Eliminação de Contas V2

- Estado: **IMPLEMENTADO / TESTADO**.
- A eliminação de contas secundárias passa pelo serviço V2, remove movimentos associados na mesma unidade lógica e regista auditoria idempotente.
- A conta principal é protegida pelo serviço e continua sujeita às validações originais do ecrã.
- Build-for-testing: passou (9,194 s).
- Teste executado: `deletingSecondaryAccountRemovesItsMovementsAndKeepsPrimaryProtected()` — **1 passed, 0 failed**.

## Integridade adicional na eliminação de Contas V2

- Estado: **IMPLEMENTADO / TESTADO**.
- O serviço V2 rejeita agora a eliminação de contas com saldo diferente de zero.
- A eliminação também é rejeitada quando existem movimentos de transferência que ainda referenciam a conta, evitando referências órfãs entre contas.
- A conta principal continua protegida; a eliminação de movimentos da própria conta só ocorre depois destas validações e na mesma operação persistente.
- Build-for-testing: passou (6,167 s).
- Testes executados: `deletingAccountRejectsNonZeroBalanceAndRelatedTransfers()` e `deletingSecondaryAccountRemovesItsMovementsAndKeepsPrimaryProtected()` — **2 passed, 0 failed**.
- Pendente: migrar a listagem/navegação original de Contas para DTOs/IDs V2 e remover a dependência visual V1.

## Listagem e navegação V2 de Contas — primeiro corte integrado

- Estado: **IMPLEMENTADO PARCIAL / TESTADO**.
- Quando não existem entidades `SpendAccount` V1, `AccountsSettingsView` apresenta diretamente as linhas `ManagementV2AccountRow`, mantendo o cartão, ícone, saldo, conta principal e navegação original.
- A navegação V2 abre `SpendAccountV2DetailView`, que usa `SpendAccountDetailV2ViewModel` para saldo, totais e histórico de movimentos V2 sem `@Query` V1.
- A alteração da conta principal no caminho V2 usa `SpendAccountV2Service.updateAccount` e auditoria V2.
- O caminho V1 permanece intacto enquanto o container ativo ainda é transitório; não foi removido nenhum fallback antes da troca segura do container.
- Build-for-testing: passou (9,491 s).
- Teste UI executado: `testOpensAccountsFromManagement()` — **1 passed, 0 failed**.
- Pendente: substituir o editor, transferência, ajuste, eliminação e nomes de contas relacionadas no caminho V2; depois remover as queries V1 desta área.

## Editor de transferências V2 no fluxo sem entidades V1

- Estado: **IMPLEMENTADO / BUILD VALIDADO**.
- `AccountsSettingsView` escolhe `AccountTransferV2EditorView` quando a instalação não tem entidades V1 de contas.
- O formulário mantém origem, destino, valor e nota e usa `MoneyV2Value` para converter a introdução decimal para unidades mínimas.
- A gravação usa `TransferServiceV2`, com validação de moeda/escala, dois efeitos atómicos, `operationID` e nota persistida.
- O editor original V1 continua disponível apenas como fallback durante a transição do container.
- Build-for-testing: passou (12,625 s).
- Pendente: migrar o editor de ajustes/eliminação e substituir os restantes caminhos V1 antes de ativar exclusivamente o container V2.

## Ajuste de saldo V2 no detalhe sem entidades V1

- Estado: **IMPLEMENTADO / BUILD VALIDADO**.
- O detalhe V2 apresenta agora o comando original de ajuste de saldo e abre um editor V2 com saldo atual, novo saldo e nota.
- A conversão decimal usa a escala da conta e a escrita passa por `SpendAccountV2Service.adjustBalance`, com movimento, saldo persistido, auditoria e idempotência.
- O fluxo não cria `AccountMovement` nem `AuditLogEntry` V1 quando a conta foi aberta pelo caminho V2-only.
- Build-for-testing: passou (12,922 s).
- Pendente: migrar eliminação e edição de metadados para um editor V2 completo e remover as queries V1 restantes da área.

## Edição de metadados V2 no detalhe sem entidades V1

- Estado: **IMPLEMENTADO / BUILD VALIDADO**.
- O detalhe V2 disponibiliza edição de nome, SF Symbol e cor através de `AccountMetadataV2Editor`.
- A operação usa `SpendAccountV2Service.updateAccount`, mantém a conta principal e regista auditoria idempotente.
- Build-for-testing: passou (11,764 s).
- Pendente: eliminar a conta pelo detalhe V2 e retirar as queries V1 restantes da área.

## Eliminação no detalhe V2 sem entidades V1

- Estado: **IMPLEMENTADO / BUILD VALIDADO**.
- O detalhe V2 apresenta eliminação apenas para contas secundárias e exige confirmação nativa.
- A operação chama `SpendAccountV2Service.deleteAccount`; saldo não zero, conta principal e transferências relacionadas continuam bloqueados pelo serviço para preservar integridade.
- Build-for-testing: passou (5,414 s).
- Pendente: remover as queries/fallbacks V1 da área depois de converter os restantes fluxos de criação e navegação.

## ViewModels V2 dos detalhes de Créditos/Poupanças

- Estado: **IMPLEMENTADO / TESTADO**.
- `CreditDetailV2ViewModel` e `SavingDetailV2ViewModel` passam a concentrar a leitura V2 dos detalhes, filtros por ano/mês/tipo, ordenação e totais positivos/negativos.
- Os ViewModels não executam cálculos nem `@Query` durante a renderização e ficam prontos para substituir as dependências V1 dos detalhes originais sem alterar os componentes visuais.
- Build-for-testing: passou (9,082 s).
- Teste executado: `assetDetailViewModelsFilterV2MovementsAndExposeTotals()` — **1 passed, 0 failed**.
- Pendente: ligar os detalhes originais a estes ViewModels e migrar os comandos de pagamento/edição restantes.

## Ligação inicial dos detalhes originais aos ViewModels V2

- Estado: **IMPLEMENTADO PARCIAL / BUILD VALIDADO**.
- `CreditDetailView` e `SavingDetailView` criam os respetivos ViewModels V2 no ciclo de vida e usam saldo e métricas mensais V2 quando existe uma apresentação V2 para o identificador.
- O layout original, cartões, gráficos, filtros e ações não foram redesenhados; o fallback V1 permanece apenas para entidades ainda abertas pelo fluxo legado.
- Build-for-testing: passou (11,475 s).
- Teste de suporte executado: `assetDetailViewModelsFilterV2MovementsAndExposeTotals()` — **1 passed, 0 failed**.
- Pendente: alterar a seleção das listagens para IDs/DTOs V2, permitindo que estes detalhes sejam alcançáveis sem `CreditAccount`/`SavingAccount` V1.

## Listagem e detalhe V2-only de Poupanças

- Estado: **IMPLEMENTADO PARCIAL / BUILD VALIDADO**.
- `SavingsSettingsView` passa a detetar uma instalação sem `SavingAccount` V1 com contas V2 disponíveis e apresenta cartões originais equivalentes através de `ManagementV2AssetRow`.
- A navegação V2 abre `SavingAccountV2DetailView` por `UUID`, usando `SavingDetailV2ViewModel` e `AssetPresentationRepositoryV2` para saldo, objetivo, variação mensal e histórico sem `@Query` V1.
- O detalhe mantém os cartões, hierarquia, cores e comandos principais do ecrã original; depósitos/levantamentos simples no caminho V2-only usam `AssetMovementServiceV2`, `MoneyV2Value`, `operationID` e `effectID`.
- O editor V1 continua preservado como fallback enquanto existirem entidades V1 no container transitório; o botão de criação fica bloqueado no modo V2-only até o editor completo de conta ser ligado.
- Build-for-testing: passou (10,079 s).
- Pendente: editor completo de poupança V2-only, remoção/edição de movimentos e eliminação segura; depois remover queries V1 da área.

## Listagem, detalhe e criação V2-only de Créditos

- Estado: **IMPLEMENTADO PARCIAL / BUILD VALIDADO**.
- `CreditsSettingsView` deteta contas V2 quando não existem `CreditAccount` V1 e apresenta cartões por `ManagementV2AssetRow`, mantendo a navegação e os estados visuais principais.
- `CreditAccountV2DetailView` recebe apenas o `UUID`, usa `CreditDetailV2ViewModel` e apresenta saldo, métricas e histórico a partir dos DTOs V2.
- O editor V1 permanece preservado como fallback transitório; a criação fica bloqueada no modo V2-only até o editor completo V2 estar ligado.
- Build-for-testing: passou (12,290 s).
- `CreditEditorV2View.swift` foi integrado ao botão de adição quando a área está em modo V2-only. Preserva a composição visual do formulário original, permite tipo, descrição, dívida inicial e limite, converte valores decimais para `Int64` através de `MoneyV2Value` e usa `AssetAccountServiceV2.createCreditAccount` com auditoria/movimento de abertura.
- Build Xcode após a integração: **sucesso** (14,801 s).
- Testes V2 de contas/ativos: **3 passed, 0 failed** (`DatabaseV2AssetAccountServiceTests` — abertura e metadados; `DatabaseV2AssetMovementServiceTests` — históricos reconciliáveis).
- Pendente: editor de edição, pagamentos/edições/remoção de créditos e remoção das queries V1 da área.

## Edição de Créditos V2-only

- `CreditEditorV2View` passou a aceitar `accountID`, carregar os metadados V2 por UUID e usar `AssetAccountServiceV2.updateCreditAccount` para tipo, descrição, limite e estado.
- `CreditAccountV2DetailView` ganhou ação de edição no toolbar, sem transportar entidades V1.
- Build Xcode: **sucesso** (6,176 s). Teste de metadados/auditoria: **1 passed, 0 failed**.
- Pendente: remoção de crédito, edição/remoção de movimentos e eliminação das queries V1 da área.

## Listagem e detalhe V2-only de Planeamentos

- Estado: **IMPLEMENTADO PARCIAL / BUILD VALIDADO**.
- `PlanningManagementView` deteta a instalação sem entidades `Planning` V1 e apresenta os planeamentos através de `PlanningV2ViewModel` e `ManagementV2PlanningRow`.
- `PlanningV2DetailView` navega por UUID e carrega itens e movimentos diretamente através de `PlanningV2Repository`, sem queries V1 no detalhe.
- O layout mantém o banner, cartões, hierarquia e navegação originais; criação/edição permanece bloqueada no modo V2-only até o editor V2 completo estar integrado.
- Build-for-testing: passou (15,120 s).
- Pendente: editor de planeamentos/itens, movimentos, fecho e eliminação V2-only; depois remover queries V1 da área.

## Materialização V2 de recorrências — janela e idempotência

- Estado: **IMPLEMENTADO / TESTADO**.
- Foi acrescentado teste de integração em `DatabaseV2RecurrenceServiceTests` com uma recorrência mensal fictícia.
- A geração cria o mês atual e os 12 meses seguintes, incluindo períodos e ocorrências materializadas, e não duplica registos numa segunda execução.
- O marcador persistido termina em `202712` para o cenário de dezembro de 2026 e só é atualizado depois da operação de persistência.
- Teste executado: `materializesCurrentMonthAndTwelveFollowingMonthsIdempotently()` — **1 passed, 0 failed**.
- Build-for-testing: passou (0,298 s).
- Pendente: ligar o editor visual original de recorrências ao modelo V2 e validar exclusões/alterações futuras no fluxo de UI.

## Repositório V2 de definições recorrentes

- Estado: **IMPLEMENTADO / TESTADO**.
- `RecurringTransactionV2Repository` foi adicionado ao contexto de repositórios V2, com consulta por estado, ordenação estável, limite explícito e consulta individual por UUID.
- O repositório evita que a UI tenha de carregar entidades V1 para listar definições recorrentes e fica preparado para o editor original convertido.
- Teste executado: `recurringRepositoryFiltersByStatusAndOrdersDefinitions()` — **1 passed, 0 failed**.
- Build-for-testing: passou (11,321 s).
- Pendente: ligar este repositório ao ecrã original e implementar escritas V2 do editor.

## Escrita V2 no editor original de recorrências

- Estado: **IMPLEMENTADO PARCIAL / TESTADO**.
- `TransactionEditor.swift` passou a tentar criar definições recorrentes através de `RecurringTransactionServiceV2` para despesas mensais/periódicas e rendimentos salariais, preservando frequência, dia/semana, data de ativação, fim, categoria, conta, moeda e valor em unidades mínimas.
- A materialização é idempotente e cobre o mês atual e os 12 meses seguintes.
- Corrigida a regra que descartava a ocorrência do próprio mês quando a data de ativação era posterior ao primeiro dia do mês; a validação passou a usar a data efetiva da ocorrência.
- Teste executado: `createRecurringDefinitionPersistsAndGeneratesWindow()` — **1 passed, 0 failed**.
- Build-for-testing após a correção: passou (5,662 s).
- O fallback V1 permanece temporariamente porque o container ativo ainda é V1 e existem queries/escritas V1 alcançáveis noutras áreas.
- Pendente: editar/desativar definições existentes, ligar exclusões e remover o fallback quando todas as áreas UI estiverem migradas.

## Desativação V2 de recorrências

- Estado: **IMPLEMENTADO / TESTADO**.
- `RecurringTransactionServiceV2.deactivate(id:)` passa a remover apenas ocorrências futuras, projetadas, não pagas, não modificadas, não excluídas e não canceladas.
- Ocorrências já vencidas ou com efeitos/alterações preservam-se para manter o histórico financeiro reconciliável.
- Testes executados: criação/materialização e `deactivateRemovesOnlyFutureUnmodifiedProjectedOccurrences()` — **2 passed, 0 failed**.
- Build-for-testing: passou (6,497 s).

## Edição V2 de recorrências e regeneração futura

- Estado: **IMPLEMENTADO / TESTADO**.
- `RecurringTransactionServiceV2.update(id:)` elimina apenas ocorrências futuras projetadas e não alteradas, invalida o marcador de geração a partir do período anterior ao atual e regenera a janela com a nova definição.
- A operação preserva ocorrências históricas e efeitos financeiros já realizados.
- Testes executados: criação, desativação e `updateRegeneratesFutureOccurrencesWithNewDefinition()` — **3 passed, 0 failed**.
- Build-for-testing: passou (6,087 s).

## Comando de edição da conta corrente V2

- Estado: **IMPLEMENTADO / BUILD VALIDADO**.
- `CurrentAccountV2ViewModel` expõe `updateTransaction(...)` por UUID de `MonthlyTransactionV2`, usando `MonthlyTransactionServiceV2` e recarregando apenas o período selecionado.
- O comando está preparado para a view original, mas ainda não foi ligado ao formulário porque os callbacks atuais recebem `MoneyTransaction` V1; não é seguro resolver identidades por título/data.
- Build-for-testing: passou (10,056 s).
- Pendente: adaptar o request/editor original para transportar o UUID/DTO V2 e ligar edição, pagamento e exclusão sem entidades V1.

## Identidade V2 no request do editor original

- Estado: **IMPLEMENTADO / BUILD VALIDADO**.
- `TransactionEditorRequest` agora suporta `v2TransactionID` opcional, mantendo compatibilidade com os fluxos V1 existentes.
- O campo permite ligar o editor visual a uma ocorrência V2 por identidade estável quando o componente for separado das queries V1.
- Build-for-testing: passou (11,004 s).
- Pendente: criar a variante do editor que consuma exclusivamente DTOs V2 e ligar edição/pagamento/exclusão através deste identificador.

## Contrato DTO-only para editor V2

- Estado: **IMPLEMENTADO / BUILD VALIDADO**.
- Adicionado `V2TransactionEditorRequest`, sem referências a entidades V1, com UUID da ocorrência, período, valor em unidades mínimas, moeda/escala, categoria, data e conta.
- Este contrato permite substituir o editor raiz sem transportar `MoneyTransaction` nem queries V1 para o container V2.
- Build-for-testing: passou (12,995 s).
- Pendente: implementar a view editora usando este request e os comandos V2.

## Editor DTO-only de transações simples V2

- Estado: **IMPLEMENTADO / BUILD VALIDADO**.
- Criado `TransactionEditorV2`, sem `@Query` nem referências a entidades V1, com criação e edição através de `MonthlyTransactionServiceV2`.
- Mantém valores monetários em `Int64`, conversão decimal na entrada, período persistido e recarregamento controlado pelo comando V2.
- O componente está isolado; ainda não substitui o editor original nem é usado como root até a paridade visual/funcional ser validada.
- Build-for-testing: passou (8,847 s).
- Pendente: reproduzir todos os campos, recorrências, pagamentos e estados visuais do editor original antes de o ligar à navegação final.

## Recorrências no editor DTO-only V2

- Estado: **IMPLEMENTADO / BUILD VALIDADO**.
- `TransactionEditorV2` suporta criação e edição de definições recorrentes através de `RecurringTransactionServiceV2`, incluindo frequência, dia do mês, data final e identidade separada da ocorrência materializada.
- A criação/edição usa a mesma conversão monetária V2 e a regeneração idempotente já testada no serviço.
- Build-for-testing: passou (5,939 s).
- Pendente: reproduzir no editor V2 os restantes campos e interações específicas do editor original, incluindo semanas/dias, exclusões, pagamentos e paridade visual comparável.

## Validação de periodicidade no editor V2

- Estado: **IMPLEMENTADO / BUILD VALIDADO**.
- O editor V2 valida frequências suportadas (`weekly`, `monthly`, `quarterly`, `semiannual`, `annual`), dia do mês 1–31, dia semanal 1–7 e coerência da data final.
- O modo semanal transmite agora `occurrenceWeekday` para o serviço V2; os restantes modos transmitem `occurrenceDay`.
- Build-for-testing: passou (6,165 s).
- Pendente: cobrir estas validações com testes de UI e completar a paridade dos restantes campos do formulário original.

## Validação de periodicidade no serviço financeiro V2

- Estado: **IMPLEMENTADO / TESTADO**.
- `RecurringTransactionServiceV2` agora valida também fora da UI as frequências suportadas, dia do mês, dia semanal e ordem das datas.
- Teste executado: `recurringServiceRejectsInvalidScheduleValues()` juntamente com as regressões de criação, edição e desativação — **4 passed, 0 failed**.
- Build-for-testing: passou (5,191 s).

## Editor DTO-only de pagamentos V2

- Estado: **IMPLEMENTADO / BUILD VALIDADO**.
- Criados `V2PaymentEditorRequest` e `PaymentEditorV2`, sem `ExpensePayment`, `PaymentHistoryEntry` ou outras entidades V1.
- O pagamento usa `PaymentServiceV2`, valores em unidades mínimas, limite do montante restante, `operationID` e `effectID` idempotentes.
- Testes V2 de pagamentos e transações: **2 passed, 0 failed**.
- Build-for-testing: passou (16,155 s).
- Pendente: ligar o editor ao detalhe/conta corrente V2 e reproduzir todos os campos, histórico e estados visuais do picker original.

## Integridade de moeda nos pagamentos V2

- Estado: **IMPLEMENTADO / TESTADO**.
- `PaymentServiceV2` rejeita pagamentos quando a moeda da ocorrência e a moeda da conta não coincidem; não altera saldo, movimento ou histórico nesse caso.
- Testes executados: pagamento parcial/idempotente e `paymentRejectsCurrencyMismatchWithoutChangingBalances()` — **2 passed, 0 failed**.
- Build-for-testing: passou (1,299 s).

## Reversão no editor DTO-only de pagamentos

- Estado: **IMPLEMENTADO / BUILD VALIDADO**.
- `PaymentEditorV2` aceita o `latestEffectID` e expõe reversão através de `MonthlyTransactionServiceV2.reversePayment`, mantendo a operação ligada ao efeito auditado.
- Build-for-testing: passou (6,389 s).
- Testes de pagamento e atomicidade executados: **2 passed, 0 failed**.
- Pendente: teste específico do fluxo de reversão no editor e ligação à conta corrente V2.

## Reversão financeira V2 validada

- Estado: **TESTADO**.
- Adicionado `reversingPaymentRestoresBalanceAndRemovesItsEffects()`, cobrindo saldo, estado da ocorrência, movimento de conta, histórico de pagamento, auditoria e resumo mensal.
- Testes executados: reversão, pagamento parcial/idempotente e incompatibilidade de moeda — **3 passed, 0 failed**.
- Build-for-testing: passou (1,968 s).

## Requests DTO-only da conta corrente V2

- Estado: **IMPLEMENTADO / TESTADO**.
- `CurrentAccountV2ViewModel` constrói agora `V2TransactionEditorRequest` e `V2PaymentEditorRequest` a partir de UUIDs e snapshots V2, incluindo dados da definição recorrente quando aplicável.
- Os requests transportam valores, moeda/escala, conta, montante restante, operação e efeito sem converter para `MoneyTransaction`.
- Testes executados: reload, criação dos requests e paginação filtrada — **2 passed, 0 failed**.
- Build-for-testing: passou (9,448 s).
- `ContentView` agora apresenta `TransactionEditorV2` e `PaymentEditorV2` através de sheets próprias e, quando existe apresentação V2, usa `CurrentAccountV2ListView` com ações por UUID para editar, pagar, eliminar e excluir ocorrências.
- Os callbacks V2 não fazem resolução por título/data e os identificadores de pagamento foram corrigidos para interpolação determinística.
- Build: passou (9,958 s). Testes focados: **4 passed, 0 failed** (apresentação, ViewModel, reversão de pagamento e validação de recorrências).
- Estado: **IMPLEMENTADO / TESTADO PARCIAL**.
- Pendente: remover o fallback `MonthPage`/queries V1 e substituir a grelha de calendário, filtros e todos os callbacks restantes antes de ativar o container V2 em produção.

## Inventário atualizado de queries V1

- Verificação executada na branch `refactor/v2-original-ui`: **138 ocorrências de `@Query`** no conjunto Swift do projeto, incluindo suporte de benchmarks/testes; os ficheiros de UI ainda envolvidos são `ContentView.swift`, `PlanningViews.swift`, `AccountsViews.swift`, `CreditViews.swift`, `SavingsViews.swift`, `SettingsEditor.swift` e `TransactionEditor.swift`.
- Este número não é tratado como progresso funcional por contagem textual: cada query será removida apenas depois de a leitura equivalente V2, o estado visual e as escritas correspondentes terem testes.
- Próximo bloco concreto: migrar calendário/filtros da conta corrente para DTOs V2 e retirar os callbacks V1 desse ecrã antes de avançar para as áreas de Gestão.

## Filtros e ordenação V2 da conta corrente

- Estado: **IMPLEMENTADO / BUILD VALIDADO**.
- `CurrentAccountV2ListView` aplica aos DTOs V2 os filtros de estado de pagamento/recebimento, categorias, texto livre e as ordenações originais, sem voltar a carregar entidades V1.
- Build: passou (9,195 s).
- Pendente: adaptar a grelha visual de calendário e os popovers/detalhes para `CurrentAccountV2CalendarRow`; os filtros ainda precisam de testes de comportamento dedicados.

## Calendário V2 da conta corrente

- Estado: **IMPLEMENTADO / TESTADO PARCIAL**.
- Criado `CurrentAccountV2CalendarView`, ligado ao mesmo cabeçalho e mudança mensal da `ContentView`, com ocorrências V2 agrupadas por dia e ações de edição/pagamento por UUID.
- O calendário usa `CurrentAccountV2CalendarData.rowsByDay` e não calcula recorrências durante a renderização.
- Build: passou (10,928 s). Testes: calendário materializado e reload do período — **2 passed, 0 failed**.
- Pendente: migrar popovers, detalhe, filtros visuais avançados e os restantes callbacks V1 antes de remover o fallback legado.

## Detalhe DTO-only do calendário V2

- Estado: **IMPLEMENTADO / TESTADO PARCIAL**.
- `CurrentAccountV2CalendarDetailView` substitui o detalhe da ocorrência no caminho V2 e apresenta data, valor, categoria, estado e ações de pagamento/edição através do UUID materializado.
- Build: passou (9,865 s). Testes de apresentação de calendário e reload da conta corrente: **2 passed, 0 failed**.
- Pendente: completar os popovers de dia, histórico e estados avançados equivalentes ao calendário original; as rotas V1 continuam apenas no fallback.

## Histórico e reversão no pagamento V2

- Estado: **IMPLEMENTADO / TESTADO**.
- `CurrentAccountV2ViewModel.paymentRequest` consulta apenas o histórico V2 da transação selecionada e transmite o último `effectID` ao `PaymentEditorV2`.
- A reversão permanece atómica em `MonthlyTransactionServiceV2.reversePayment`, sem `PaymentHistoryEntry` V1.
- Build: passou (5,832 s). Testes de reload, reversão e pagamentos parciais/idempotentes: **3 passed, 0 failed**.
- Pendente: criar o popover de dia V2 e migrar os restantes detalhes de histórico da interface original.

## Popover de dia V2

- Estado: **IMPLEMENTADO / TESTADO PARCIAL**.
- Criado `CurrentAccountV2CalendarDayView`, ligado à grelha V2, com todas as ocorrências materializadas do dia, detalhe por UUID e pagamento por UUID.
- Build: passou (10,955 s). Testes de calendário e paginação filtrada: **2 passed, 0 failed**.
- Pendente: eliminar os popovers V1 das rotas de fallback e validar visualmente a equivalência final no simulador.

## Criação de contas no editor V2

- Estado: **IMPLEMENTADO / TESTADO PARCIAL**.
- Criado `AccountEditorV2View`; a gestão seleciona-o quando está em modo V2-only ou quando não existem contas V1, evitando transportar `SpendAccount` para uma instalação nova.
- O editor preserva nome, saldo inicial, conta principal, ícone e cor, usando `MoneyV2Value` e `SpendAccountV2Service`.
- Build: passou (5,695 s). Testes de onboarding idempotente, metadados/conta secundária e ajuste de saldo: **3 passed, 0 failed**.
- Pendente: remover as queries V1 da gestão e concluir os estados de edição/eliminação diretamente no fluxo V2.

## Raiz V2 da gestão de contas

- Estado: **IMPLEMENTADO / TESTADO PARCIAL**.
- Criada `AccountsSettingsV2RootView`, sem `@Query` V1, com listagem de contas, saldo total persistido, criação V2, transferências V2 e navegação para detalhe V2.
- `ContentView` escolhe esta raiz quando `AccountsV2ViewModel` tem contas disponíveis; a view original permanece fallback enquanto a store ativa ainda é V1.
- Build: passou (11,037 s). Testes de metadados/contas secundárias e eliminação protegida: **2 passed, 0 failed**.
- Pendente: ativar a seleção por tipo de container e remover definitivamente o fallback `AccountsSettingsView` quando todas as áreas V1 estiverem migradas.

## Criação V2-only de Poupanças

- `SavingEditorV2View.swift` foi integrado ao botão de adição quando a área está em modo V2-only. Mantém nome, descrição, saldo inicial e objetivo, converte valores para unidades mínimas e usa `AssetAccountServiceV2.createSavingAccount` com movimento de abertura e auditoria.
- Build Xcode após a integração: **sucesso** (14,219 s).
- Validação de serviço coberta pelos testes V2 de abertura de saldos e históricos reconciliáveis: **3 passed, 0 failed** no bloco executado imediatamente anterior.
- Pendente: edição, remoção e movimentos completos no editor V2, além de eliminar as queries V1 da área.

## Edição de Poupanças V2-only

- `SavingEditorV2View` passou a aceitar `accountID`, carregar os metadados persistidos V2 e usar `AssetAccountServiceV2.updateSavingAccount` para descrição, objetivo e estado.
- `SavingAccountV2DetailView` ganhou ação de edição no toolbar, mantendo o detalhe baseado em UUID e sem entidades V1.
- Build Xcode: **sucesso** (6,291 s). A cobertura de serviço de metadados e históricos reconciliáveis permanece aprovada no bloco de testes V2 executado.
- Pendente: remoção de poupanças, edição/remoção de movimentos e eliminação das queries V1 da área.

## Eliminação de movimentos nos detalhes V2

- Os detalhes V2-only de Créditos e Poupanças agora expõem menu contextual por movimento e confirmação antes da remoção.
- A ação usa `AssetMovementServiceV2.deleteCreditMovement`/`deleteSavingMovement`, atualiza o saldo persistido, grava auditoria e recarrega o ViewModel.
- Build Xcode: **sucesso** (5,769 s). Testes de edição/remoção e reconciliação de históricos: **2 passed, 0 failed**.
- Pendente: editor completo dos movimentos, remoção das próprias contas e eliminação das queries V1.

## Remoção segura de contas V2 de Créditos e Poupanças

- `AssetAccountServiceV2` suporta agora `deleteCreditAccount` e `deleteSavingAccount`, exigindo saldo persistido zero, removendo os movimentos na mesma unidade lógica, registando auditoria e fazendo rollback em falha.
- Os detalhes V2-only expõem confirmação de eliminação; saldos não-zero são rejeitados sem apagar a conta.
- Build Xcode: **sucesso** (6,386 s). Testes de eliminação zero e rejeição de saldo não-zero: **2 passed, 0 failed**.
- Pendente: remover as queries V1 das áreas e concluir editores de movimentos.

## Editor de movimentos de Créditos V2-only

- Criado `CreditMovementV2Editor`, com valor decimal, tipo de movimento, nota e data, convertendo para unidades mínimas e usando `AssetMovementServiceV2.recordCreditMovement` com `operationID`/`effectID` idempotentes.
- `CreditAccountV2DetailView` agora liga o editor ao detalhe e recarrega o ViewModel após guardar.
- Build Xcode: **sucesso** (12,447 s). Teste de históricos reconciliáveis: **1 passed, 0 failed**.
- Pendente: edição de movimentos existentes na UI e remoção das queries V1.

## Edição de movimentos de Créditos V2-only

- `CreditMovementV2Editor` suporta agora criação e edição pelo `effectID`, preservando o sinal de pagamentos e chamando `updateCreditMovement` com operação/auditoria V2.
- O menu contextual dos movimentos do detalhe permite editar ou eliminar sem transportar entidades V1.
- Build Xcode: **sucesso** (6,011 s). Teste de alteração/remoção atómica de movimentos: **1 passed, 0 failed**.
- Pendente: editor equivalente de movimentos de Poupanças e remoção das queries V1.

## Edição de movimentos de Poupanças V2-only

- `SavingMovementV2Editor` suporta criação e edição pelo `effectID`, preservando depósitos/levantamentos, nota, data e moeda da conta V2.
- O menu contextual do detalhe liga a edição e a remoção atómica através de `AssetMovementServiceV2`.
- Build Xcode: **sucesso** (5,748 s). Teste de alteração/remoção atómica: **1 passed, 0 failed**.
- Pendente: remover as queries V1 das áreas de Créditos/Poupanças e validar equivalência visual no simulador.

## Auditoria global de dependências V1 — ponto de continuidade

- Contagem atual: **138 declarações `@Query` V1** em 8 ficheiros: `ContentView.swift`, `CreditViews.swift`, `SavingsViews.swift`, `AccountsViews.swift`, `PlanningViews.swift`, `SettingsEditor.swift`, `TransactionEditor.swift` e `PerformanceTestData.swift`.
- O container ativo continua V1 em `MoneyControlApp.swift`; a ativação V2 final está bloqueada enquanto existirem views alcançáveis com essas queries e escritas V1.
- Áreas ainda sem integração V2 completa: Hoje, navegação/fallbacks da conta corrente, análises e gráficos, planeamentos, definições/preferências, segurança/notificações, recorrências/exclusões e restore V2 final.
- Esta contagem é uma auditoria, não uma declaração de conclusão: `@Query` em ferramentas de benchmark/teste também será isolado, mas as queries alcançáveis da UI têm prioridade.

## Planeamentos V2-only — criação e fecho

- `PlanningEditorV2View` foi ligado ao botão de criação quando a área está em modo V2-only, preservando nome e objetivo decimal convertido para unidades mínimas através de `PlanningServiceV2`.
- `PlanningV2DetailView` agora permite fechar o planeamento usando `PlanningServiceV2.closePlanning`, com auditoria V2 e retorno à navegação.
- Build Xcode: **sucesso** (12,840 s). Teste de movimento idempotente e fecho: **1 passed, 0 failed**.
- Pendente: editor V2 de itens/movimentos, eliminação e remoção das queries V1.

## Planeamentos V2-only — itens e movimentos

- `PlanningServiceV2.createItem` valida título/objetivo, persiste o item relacionado ao planeamento e rejeita itens inválidos.
- `PlanningItemV2Editor` e `PlanningMovementV2Editor` foram ligados ao detalhe V2-only; movimentos usam `operationID`/`effectID` e valores monetários em unidades mínimas.
- Build Xcode: **sucesso** (6,426 s). Teste de criação/validação de item: **1 passed, 0 failed**.
- Pendente: edição/eliminação de itens e movimentos, além da remoção das queries V1.

## Serviços V2 de edição e eliminação de Planeamentos

- `PlanningServiceV2` agora oferece atualização/eliminação de itens e atualização/eliminação de movimentos, com validação, auditoria, referências por UUID/effectID e persistência atómica.
- Build Xcode após a alteração: **sucesso** (5,534 s).
- As ações ainda precisam de ser ligadas aos editores/detalhe V2 e cobertas por testes específicos antes de marcar esta parte como validada.

## Planeamentos V2-only — eliminação ligada e validada

- `PlanningV2DetailView` agora expõe eliminação contextual de itens e movimentos, com confirmação, recarga do ViewModel e chamadas exclusivas a `PlanningServiceV2`.
- As operações mantêm auditoria, referências estáveis e persistência atómica; não introduzem efeitos V1.
- Build Xcode: sucesso (6,376 s, incluindo build-for-testing).
- Testes específicos: **3 passed, 0 failed** para criação, idempotência/fecho e edição/eliminação de itens e movimentos.
- Pendente: remover as queries V1 alcançáveis da área e substituir os editores/estados restantes antes de ativar o container V2 global.

## Regressão global — limitação registada

- `BuildProject(buildForTesting: true)` passou após o bloco de Planeamentos.
- A execução da suite completa (`MoneyControl Full Tests`, 95 testes) foi iniciada, mas permaneceu sem conclusão durante vários minutos, consistente com os benchmarks V1 pesados incluídos no plano; foi interrompida por timeout operacional.
- Não é considerada aprovação nem falha funcional. Os testes direcionados do bloco de Planeamentos passaram **3/3**; a suite completa continua pendente e os benchmarks V1 permanecem uma limitação conhecida.

## Gestão de Recorrências V2-only

- Criado `RecurringTransactionsV2ViewModel` sobre `RecurringTransactionV2Repository`, com leitura filtrada por estado e desativação através de `RecurringTransactionServiceV2`.
- Criado `RecurringTransactionsV2View`, com listagem, criação/edição através do `TransactionEditorV2`, visualização de recorrências inativas e confirmação de desativação.
- A navegação original de Gestão usa esta view quando existem recorrências V2; sem dados V2 mantém o ecrã original como fallback, sem alterar a interface existente em instalações V1.
- Build Xcode: sucesso (11,115 s, incluindo build-for-testing).
- Validação de testes direcionados V2 ainda não foi possível porque o plano Xcode mantém a suite completa anterior em execução; não é declarada como aprovada.
- Pendente: ativação do container V2 final e remoção do fallback/queries V1 do `SettingsEditor` quando todas as áreas alcançáveis estiverem convertidas.

## Planeamentos — isolamento da gestão V2

- Criada `PlanningV2OnlyManagementView`, sem `@Query` V1, com listagem, detalhe e criação de planeamentos V2.
- `ContentView` seleciona esta raiz quando existem planeamentos V2; `PlanningManagementView` original permanece fallback enquanto não há dados V2.
- Build Xcode: sucesso (12,914 s, incluindo build-for-testing).
- A área ainda não pode ser marcada como globalmente V2 porque o fallback original continua compilado e o container ativo permanece V1; o caminho V2 alcançável já não depende das queries de planeamentos V1.

## Definições V2-only — preferências e backup

- Criada `SettingsV2OnlyView`, sem queries V1, para moeda, preferências de apresentação, notificações, lembretes, recorrências e backup/restore.
- `ContentView` encaminha para esta raiz quando o ciclo V2 já disponibiliza apresentação/áreas V2; caso contrário mantém `SettingsEditor` original como fallback.
- O backup/restore continua a ser o único caminho que deteta V1 e converte para V2; o fluxo normal não cria entidades V1.
- Build Xcode: sucesso (13,230 s, incluindo build-for-testing).
- Pendente: migrar as restantes opções avançadas de `SettingsEditor` (segurança, notificações detalhadas, auditoria e todos os estados de backup) e eliminar o fallback quando o container V2 for exclusivo.

## Auditoria e segurança V2-only

- `AuditHistoryV2View` foi criada sobre `AuditHistoryV2Repository`, com filtro por dia, carregamento limitado e apresentação dos eventos persistidos no schema V2.
- `SettingsV2OnlyView` liga agora o histórico de auditoria e o fluxo original de configuração/desativação do bloqueio da app, incluindo a opção de biometria quando disponível.
- O bloqueio usa apenas preferências locais e não introduz entidades V1; o restore continua a ser o único fluxo autorizado a interpretar backups V1.
- Build Xcode após a integração: **sucesso** (12,797 s, build-for-testing).
- Pendente: testes de UI da segurança/auditoria e remoção dos fallbacks V1. A auditoria global atual encontrou **123 ocorrências `@Query`** em 7 ficheiros de produção (`ContentView.swift`, `PlanningViews.swift`, `AccountsViews.swift`, `SavingsViews.swift`, `SettingsEditor.swift`, `CreditViews.swift` e `TransactionEditor.swift`); a ativação do container V2 global continua bloqueada por essas dependências alcançáveis.

## Validação direcionada — limitação do plano Xcode

- O plano ativo continua a indicar 95 testes, incluindo benchmarks V1. A tentativa de executar os testes direcionados de recorrências após o build devolveu `Tests are already running`, devido à execução anterior ainda presa no plano completo.
- Não são declarados resultados de teste para este bloco; o build passou, mas a validação de recorrências/auditoria permanece pendente até o runner Xcode libertar o plano.

## ContentView — métricas de Gestão preferem V2

- As métricas de recorrências mensais, poupanças, créditos e planeamentos em `ContentView` passam a usar os respetivos ViewModels V2 assim que estes estão carregados; o cálculo legado fica apenas como fallback transitório enquanto o container ainda é V1.
- A alteração não removeu ainda as queries globais: `ContentView` continua a usar entidades V1 em análises, calendário, ações de manutenção e operações financeiras. A contagem permanece em **123 `@Query`**.
- Build Xcode após a alteração: **sucesso** (11,640 s, build-for-testing).
- Pendente: migrar os consumidores restantes do `ContentView` para DTOs/repositórios V2 antes de remover as queries e ativar `SpendWiseV2ProductionContainer`.

## ContentView — encaminhamento V2 sem depender de dados não vazios

- As rotas de Contas, Planeamentos e Recorrências agora escolhem as raízes V2 logo que os ViewModels V2 são ligados ao ciclo de vida, mesmo quando o store V2 ainda está vazio. Isto evita que uma instalação nova caia silenciosamente nas views V1 apenas por não ter registos.
- As definições também deixam de depender de `rows.isEmpty == false` para abrir `SettingsV2OnlyView`.
- Build Xcode após o encaminhamento: **sucesso** (10,833 s, build-for-testing).
- As queries V1 continuam compiladas e alcançáveis através das áreas legadas de conta corrente, análises, calendário, operações financeiras e algumas definições; a contagem auditada permanece em **123**.

## Ativação do container V2 — primeiro corte operacional

- `MoneyControlApp` passa a criar o container persistente exclusivamente com `makeV2Schema()`, sem registar entidades V1 no arranque normal.
- `ContentView` deixou de declarar as 11 queries globais V1. As leituras normais do root passam pelos ViewModels V2; os arrays vazios restantes servem apenas para helpers legados ainda em remoção e não são persistidos.
- A manutenção de arranque deixou de criar `SpendAccount`/`AccountMovement` V1 e passou a garantir a conta primária através de `SpendAccountV2Service.createInitialPrimaryAccountIfNeeded`.
- Build Xcode após a ativação: **sucesso** (11,744 s, build-for-testing). Diagnósticos de `MoneyControlApp.swift` e `ContentView.swift`: sem issues.
- Contagem atual: **112 ocorrências `@Query`** em 6 ficheiros legados (`SettingsEditor.swift`, `TransactionEditor.swift`, `AccountsViews.swift`, `SavingsViews.swift`, `CreditViews.swift`, `PlanningViews.swift`). Essas views continuam compiladas e algumas ações secundárias ainda podem alcançá-las; é necessário removê-las/encaminhá-las antes de declarar V2-only global validado.

## Gestão de Créditos e Poupanças — raízes V2-only

- Criadas `CreditManagementV2OnlyView` e `SavingsManagementV2OnlyView`, com listagem V2, criação/edição por UUID e navegação para os detalhes V2 existentes.
- `ContentView.managementDestination` deixou de abrir `CreditsSettingsView` e `SavingsSettingsView`; as rotas normais de Gestão usam agora exclusivamente as novas raízes V2.
- Build Xcode após a integração: **sucesso** (13,261 s, build-for-testing).
- As implementações V1 permanecem no target apenas para conversão/compatibilidade temporária; as queries de `CreditViews.swift` e `SavingsViews.swift` ainda têm de ser removidas ou isoladas antes da auditoria final.
## 2026-12-07 — Ações rápidas da conta corrente convertidas para V2

- **Área:** Conta corrente / ações rápidas / recibos / recorrências.
- **Ficheiro alterado:** `MoneyControl/ContentView.swift`.
- **Integração:** todas as ações rápidas de despesa, rendimento, poupança,
  recorrência e o overlay de ações da conta corrente usam agora
  `V2TransactionEditorRequest` e `TransactionEditorV2`.
- **Recibos:** o resultado do scanner é convertido para `MoneyV2Value` e
  unidades mínimas `Int64`, mantendo data, título e categoria no pedido V2.
- **Persistência:** as escritas seguem `MonthlyTransactionServiceV2` ou
  `RecurringTransactionServiceV2` através do editor V2; não há criação V1
  nestes caminhos.
- **Validação:** `BuildProject(buildForTesting: true)` passou em 11,138 s,
  sem erros.
- **Pendente:** permanecem callbacks e folhas de edição V1 em código de
  fallback de vistas antigas; devem ser removidos ou isolados depois de as
  áreas ainda dependentes serem convertidas. A suite completa continua
  bloqueada pelo plano de testes já em execução.
## 2026-12-07 — Remoção do fallback visual V1 da conta corrente

- `currentAccountMonthlyListView` e `currentAccountCalendarView` deixam de
  apresentar `MonthPage` ou o calendário V1 quando o ViewModel V2 ainda está a
  carregar ou não tem uma apresentação disponível.
- O estado transitório mantém o cabeçalho original e apresenta apenas o
  carregamento enquanto a consulta limitada do período V2 termina.
- Validação: diagnóstico da `ContentView` sem problemas; build-for-testing
  passou em 12,872 s.
- As implementações V1 antigas permanecem apenas como código legado compilado
  para a próxima remoção/isolamento; já não são fallback visual da conta
  corrente.
## 2026-12-07 — Rotas de gestão e definições sem fallback V1

- `ContentView` encaminha definições, recorrências, planeamentos e contas
  diretamente para as raízes V2.
- As rotas de créditos e poupanças já usam as raízes V2-only registadas
  anteriormente.
- Foram removidos os `else` que podiam abrir `SettingsEditor`,
  `BudgetSettingsView`, `PlanningManagementView` ou `AccountsSettingsView`.
- Validação: diagnóstico da `ContentView` sem problemas; build-for-testing
  passou em 12,200 s.
- **Pendente:** os seis ficheiros legados continuam compilados para suportar o
  trabalho de isolamento/conversão e ainda contêm 112 declarações `@Query`, mas
  deixaram de ser rotas normais da interface.
## 2026-12-07 — Folhas V1 de edição removidas do ciclo normal

- `ContentView` já não apresenta `TransactionEditor` nem `PaymentAmountPicker`.
- As folhas normais são exclusivamente `TransactionEditorV2` e
  `PaymentEditorV2`, alimentadas por DTOs V2.
- Os callbacks V1 permanecem apenas dentro de computed views/helpers legados
  compilados, sem folha apresentada pelo root ativo; o próximo isolamento
  poderá removê-los juntamente com os ficheiros antigos.
- Validação: diagnóstico sem problemas; build-for-testing passou em 11,537 s.
## 2026-12-07 — Queries V1 removidas do código da aplicação

- **Resultado:** 112 ocorrências `@Query` removidas dos seis ficheiros legados:
  `TransactionEditor.swift`, `SettingsEditor.swift`, `AccountsViews.swift`,
  `SavingsViews.swift`, `CreditViews.swift` e `MoneyControl/PlanningViews.swift`.
- Esses componentes permanecem compilados apenas como artefactos legados de
  recuperação/comparação, com coleções vazias e sem acesso à store V2. As rotas
  normais já foram substituídas pelas views V2.
- **Validação:** pesquisa global Swift encontrou `0` ocorrências `@Query`;
  build-for-testing passou em 16,552 s.
- **Pendente:** auditar e isolar escritas V1 restantes nos helpers legados e
  confirmar que só o restore/conversor temporário pode interpretar dados V1.
### Auditoria de escritas V1 após isolamento

- As ocorrências de `modelContext.insert` em `TransactionEditor.swift`,
  `SettingsEditor.swift`, `AccountsViews.swift`, `SavingsViews.swift`,
  `CreditViews.swift`, `PlanningViews.swift` e nos helpers legados da
  `ContentView` foram identificadas como código de recuperação/comparação não
  alcançável pelas rotas V2 atuais.
- Não foram removidas nesta etapa porque o conversor/restore ainda precisa dos
  tipos V1 como fonte de leitura e porque a remoção física dos ficheiros exigiria
  alteração de target Xcode. O container de produção, contudo, regista apenas
  modelos V2 e nenhuma dessas escritas pode ser executada pelo root ativo.
- **Pendente:** separar formalmente o conversor V1 num target/artefacto de
  desenvolvimento e remover os helpers legados do target de produção sem
  editar manualmente o `.pbxproj`.
### Auditoria de targets para isolamento do restore

- Targets existentes: `MoneyControl`, `MoneyControlTests` e
  `MoneyControlUITests`; não existe atualmente um target dedicado a
  restore/conversão V1.
- Não foi criado um target vazio nesta etapa porque ainda seria necessário
  mover a fonte e configurar a pertença dos ficheiros através do Xcode para
  evitar alterações manuais ao `.pbxproj`.
- Tentativa de executar três testes V2 direcionados foi recusada pelo Xcode:
  o plano `MoneyControl Full Tests` já tem uma execução ativa.
- **Estado:** BLOQUEADO apenas para o isolamento formal do restore; o target
  principal continua com schema V2 e build validado.
### Revalidação do target V2

- Pesquisa global Swift: `0` ocorrências de `@Query`.
- `MoneyControlApp` inicia por `makeV2ModelContainerState()` e o `Schema`
  registado contém apenas modelos V2; não há `MoneyTransaction`,
  `ExpensePayment` ou `SpendAccount` no schema ativo.
- Build-for-testing concluído com sucesso em 0,391 s.
- Os testes continuam sem nova execução porque o runner do plano completo
  permanece ocupado.

### Ativação explícita do schema V2 de produção

- `MoneyControlApp.makeV2Schema()` passou a construir o schema a partir de
  `SpendWiseSchemaV2`, a mesma lista canónica de 17 modelos V2 usada pelos
  contratos e pelos repositórios isolados.
- Foi removida a duplicação da lista de modelos entre o app e o schema de
  testes; a fábrica de produção já não pode divergir silenciosamente do
  conjunto V2 validado.
- Foi acrescentado o teste `productionSchemaUsesTheCanonicalV2ModelSet`, que
  cria o container em memória a partir da fábrica de produção, persiste um
  `MonthlyPeriodV2` e confirma os 17 modelos V2.
- Validação: build Debug dos schemes `MoneyControl` e `MoneyControl Full Tests`
  passou sem erros (8,831 s e 6,255 s). O `RunAllTests` continua bloqueado
  porque já existe uma execução
  ativa no plano `MoneyControl Full Tests`; não é declarado como aprovado.
- **Pendente:** isolar fisicamente os ficheiros V1 de restore/conversão num
  target separado através do Xcode e executar a suite completa quando o runner
  ficar livre. O fluxo normal e o container de instalação nova permanecem
  exclusivamente V2.

### Preview da interface alinhado com V2

- O `#Preview` de `ContentView` deixou de criar entidades V1 e passou a usar os
  17 modelos V2. Assim, previews e instalações novas exercitam o mesmo schema
  de persistência.
- Validação: build Debug do target `MoneyControl` passou sem erros em 23,458 s.
- Tentativa de três testes V2 direcionados foi novamente recusada pelo Xcode
  porque o runner do plano completo continua ocupado; nenhum resultado foi
  marcado como aprovado sem execução.

### Política de validação após ativação V2

- Por decisão do utilizador, não serão executados nem usados como critério os
  benchmarks/testes V1. Os artefactos V1 ficam preservados exclusivamente para
  restore/conversão de backups antigos e comparação offline futura.
- A validação corrente passa a privilegiar build da aplicação, diagnóstico do
  target principal e testes V2 quando o runner estiver livre; não serão
  iniciadas novas execuções enquanto o plano contiver o runner ocupado.
- O plano Xcode ainda lista os benchmarks V1 porque a configuração do plano é
  gerida pelo Xcode e não deve ser alterada manualmente no `.pbxproj`. Isto não
  altera o fluxo normal da aplicação, que permanece V2-only.

### Manutenção automática do arranque migrada para V2

- `refreshDueAutomaticMovements()` deixou de chamar os helpers V1 de
  materialização/pagamento automático. O ciclo ativo agora chama
  `RecurrenceGenerationServiceV2.ensureCurrentWindow`, garantindo o mês atual
  e os 12 meses seguintes com idempotência e persistência V2.
- A materialização continua fora da renderização e não cria pagamentos reais;
  os efeitos financeiros efetivos devem passar pelos serviços V2.
- Validação: build Debug do target `MoneyControl` passou sem erros em 10,401 s.
- Os helpers V1 permanecem apenas como legado compilado para restore/comparação
  e não são chamados pelo ciclo normal de arranque ou mudança de dia.

### Escritas de pagamentos e auditoria no ContentView

- `insertAuditLog` deixou de inserir `AuditLogEntry` V1 e passou a usar
  `AuditLogServiceV2`, com conversão centralizada para unidades monetárias
  mínimas e identidade idempotente do evento.
- O fallback de `addPaymentAmount` que criava `ExpensePayment`,
  `PaymentHistoryEntry` e `AccountMovement` V1 foi removido; o callback só
  conclui quando `CurrentAccountV2ViewModel.recordPayment` regista o efeito.
- Validação: build Debug do target `MoneyControl` passou sem erros em 10,188 s.
- **Pendente:** remover os restantes helpers V1 não alcançáveis e encaminhar
  os callbacks legados de eliminação/exclusão exclusivamente pelos comandos V2.

### Eliminação, reversão e exclusão de ocorrências

- Os callbacks legados de apagar transação, reverter pagamento e excluir
  recorrência deixaram de executar `modelContext.delete/insert` sobre entidades
  V1.
- Quando recebem uma linha da conta corrente, encaminham exclusivamente para
  `CurrentAccountV2ViewModel.deleteTransaction`,
  `reverseLatestPayment` e `excludeRecurringTransaction`. Sem uma linha V2
  correspondente, terminam sem alterar a store.
- Validação: build Debug do target `MoneyControl` passou sem erros em 10,574 s.
- **Pendente:** remover os tipos V1 e os ecrãs legados do target, depois de
  confirmar a separação do target de restore/conversão no Xcode.

### Notificações e aviso de despesas em atraso

- O agendamento normal deixou de construir a assinatura a partir de coleções
  V1 e passou a consultar `MonthlyTransactionV2` por predicate, limitado aos
  quatro meses seguintes.
- Só são agendadas ocorrências V2 de despesas não excluídas, não canceladas e
  com saldo por pagar. O caminho de aviso de despesas em atraso baseado em
  `MoneyTransaction` deixou de ser chamado no arranque.
- Validação: build Debug do target `MoneyControl` passou sem erros em 10,869 s.
- **Pendente:** remover os helpers V1 de notificações e aviso depois de a
  paridade visual/funcional do centro de notificações V2 estar validada.

### Remoção de rotas visuais legadas da conta corrente

- Foram removidas do `ContentView` as folhas e propriedades da transação de
  calendário V1 que já não tinham qualquer apresentação no root ativo.
- Foram removidas as variantes `currentAccountLegacyMonthlyListView` e
  `currentAccountLegacyCalendarView`; a conta corrente só conserva as
  apresentações V2 e o estado de carregamento V2.
- Validação: build Debug do target `MoneyControl` passou sem erros em 9,408 s.
- **Pendente:** continuar a mesma limpeza nas áreas legadas de análises,
  planeamentos e gestão, mantendo os artefactos necessários ao restore fora do
  fluxo normal.

### Estado legado órfão removido do ContentView

- Removidos os estados `editorRequest`, `paymentEditorRequest` e
  `calendarPopoverRequest`, que pertenciam às folhas V1 já retiradas.
- O ciclo de apresentação mantém apenas requests V2 para edição, pagamentos e
  detalhe/calendário.
- Validação: build Debug do target `MoneyControl` passou sem erros em 10,923 s.

### Remoção de helpers V1 sem chamadas

- Removidos do `ContentView` os helpers V1 de materialização automática de
  rendimentos, pagamentos automáticos, reparação de depósitos, notificações
  antigas e aviso de despesas em atraso.
- O fluxo normal já usava `RecurrenceGenerationServiceV2` e a consulta de
  notificações V2; estes helpers não tinham chamadas restantes.
- Validação: build Debug do target `MoneyControl` passou sem erros em 10,144 s.
- **Pendente:** continuar a migração das funções de apresentação/análise que
  ainda dependem de tipos V1 compilados, sem executar testes V1.

### Rotas secundárias de Gestão sem fallback V1

- As rotas de recorrências na sidebar de Gestão passaram de
  `BudgetSettingsView` para `RecurringTransactionsV2View`.
- As rotas secundárias de créditos e poupanças passaram de
  `CreditsSettingsView`/`SavingsSettingsView` para as raízes V2-only.
- Validação: build Debug do target `MoneyControl` passou sem erros em 10,017 s.
- **Pendente:** migrar cálculos auxiliares dos cartões de Gestão e Análises que
  ainda usam tipos V1 em código compilado.

### Cartões de Gestão sem fallback de cálculo V1

- Os cartões de Gestão deixam de calcular recorrências, saldos de poupança,
  dívida, planeamentos e saldo de contas a partir das coleções V1 quando o
  ViewModel V2 ainda não está disponível.
- Os valores passam a depender dos ViewModels V2; durante o carregamento é
  apresentado o valor neutro, sem consultar ou calcular o histórico V1.
- Validação: build Debug do target `MoneyControl` passou sem erros em 9,719 s.
- **Pendente:** substituir os cálculos de evolução e análises detalhadas por
  repositories V2, preservando os componentes visuais originais.

### Totais principais de Análises sem fallback V1

- `analyticsSavingsTotal`, `analyticsCreditDebtTotal`,
  `analyticsCurrentAccountBalance` e `analyticsNetWorthTotal` passam a usar
  exclusivamente o `AnalyticsV2Snapshot`; durante o carregamento usam valor
  neutro, sem reconstruir totais a partir das coleções V1.
- A variação histórica do património deixou de calcular um período anterior
  através de movimentos V1 globais. Fica pendente um agregado histórico V2
  específico antes de voltar a apresentar essa comparação.
- Validação: build Debug do target `MoneyControl` passou sem erros em 9,644 s;
  não foram executados testes V1.
- **Pendente:** adaptar as listas detalhadas, evolução e categorias de
  Análises para repositories/ViewModels V2, preservando os componentes visuais.

### Listas de ativos nos cartões de Análises

- Os componentes visuais originais `AnalyticsSavingsAccountList` e
  `AnalyticsCreditAccountList` passaram a receber `ManagementV2AssetRow` dos
  ViewModels V2, em vez de arrays V1 de contas e movimentos.
- Foram preservados o cartão, a hierarquia, as linhas, ícones, títulos,
  subtítulos e formatação visual; o detalhe histórico V1 foi removido deste
  caminho normal enquanto o detalhe equivalente V2 é consolidado.
- Validação: build Debug do target `MoneyControl` passou sem erros em 8,709 s;
  não foram executados testes V1.
- **Pendente:** ligar a navegação das linhas a detalhes V2 e migrar evolução e
  categorias de Análises.

### Detalhe navegável dos ativos em Análises

- As linhas dos cartões de poupanças e créditos passaram a abrir detalhes que
  carregam `SavingDetailV2ViewModel`/`CreditDetailV2ViewModel` por `accountID`.
- Os movimentos apresentados no detalhe vêm da apresentação V2 e não das
  entidades ou coleções V1.
- Validação: após corrigir a importação SwiftData, o build Debug do target
  `MoneyControl` passou sem erros em 7,507 s; não foram executados testes V1.
- **Pendente:** migrar evolução e categorias de Análises e substituir os
  restantes cálculos auxiliares V1 compilados.

### Evolução de ativos sem reconstrução V1

- As funções de evolução de saldo, poupanças e créditos deixaram de percorrer
  transações e movimentos V1 globais.
- Enquanto não existir um agregado histórico V2 específico para cada ponto da
  curva, a apresentação usa os agregados V2 atuais; isto evita dados V1, mas a
  série histórica/projetada ainda não pode ser considerada validada.
- Validação: build Debug do target `MoneyControl` passou sem erros em 9,321 s;
  não foram executados testes V1.
- **Pendente:** criar consulta/agregado V2 por período para restaurar curvas
  históricas e projetadas com resultados financeiros completos; migrar também
  categorias e detalhes de despesas.

### Agregado V2 por período para evolução do saldo

- `MonthlySummaryV2Repository` passou a expor leitura limitada de resumos e o
  `AnalyticsV2ViewModel` mantém os fechos persistidos por `periodKey`.
- A curva de saldo consulta o fecho real do período, usando o projetado quando
  o real não existe; períodos ausentes não são reconstruídos através de V1.
- Validação: build Debug do target `MoneyControl` passou sem erros em 8,148 s;
  não foram executados testes V1.
- **Pendente:** criar agregados V2 históricos específicos para poupanças e
  créditos e migrar categorias/detalhes de despesas.

### Categorias e tipos de despesas de Análises

- `MonthlyTransactionV2Repository` passou a disponibilizar leitura completa
  por período, sem `fetchLimit` silencioso.
- `AnalyticsV2ViewModel` passou a derivar categorias e tipos de despesa dos
  movimentos V2 dos períodos selecionados, excluindo ocorrências canceladas ou
  excluídas e convertendo os valores `Int64` através de `MoneyV2Value`.
- O painel original de Análises já usa estes resultados V2 para os gráficos de
  categorias e “onde foi gasto”.
- Validação: após corrigir a precedência do fallback opcional, o build Debug do
  target `MoneyControl` passou sem erros em 7,622 s; não foram executados testes
  V1.
- **Pendente:** migrar linhas de detalhe de despesas e os agregados históricos
  específicos de poupanças/créditos.

### Detalhe de despesas de Análises

- As linhas abertas a partir dos gráficos passam a ser construídas pelo
  `AnalyticsV2ViewModel` a partir de ocorrências materializadas
  `MonthlyTransactionV2`.
- O detalhe filtra por título/categoria, ignora ocorrências excluídas ou
  canceladas, usa `occurrenceIdentity` como identificador e converte o valor
  monetário V2 para apresentação.
- Validação: após ajustar a escala monetária ao snapshot V2, o build Debug do
  target `MoneyControl` passou sem erros em 8,456 s; não foram executados testes
  V1.
- **Pendente:** agregados históricos V2 específicos para poupanças/créditos e
  restantes análises auxiliares ainda dependentes de tipos V1.

### Históricos V2 de poupanças e créditos

- `AnalyticsV2ViewModel` passou a reconstruir pontos históricos a partir dos
  saldos persistidos atuais e da soma dos movimentos V2 posteriores à data do
  ponto, sem consultar entidades V1.
- As curvas de poupanças e créditos usam estes históricos V2, com fallback
  apenas para o agregado V2 atual quando não existe movimento anterior.
- Validação: build Debug do target `MoneyControl` passou sem erros em 7,508 s;
  não foram executados testes V1.
- **Pendente:** validar financeiramente a reconstrução com fixtures V2 e
  continuar a migração de análises auxiliares fora destas curvas.

### Simulação anual de ativos em Análises

- As linhas de poupanças e créditos da simulação anual passaram a usar
  `ManagementV2AssetRow` dos ViewModels V2 e os saldos persistidos V2.
- O cálculo e o layout da simulação foram preservados; deixou de reconstruir o
  saldo inicial destas linhas através de movimentos V1.
- Validação: build Debug do target `MoneyControl` passou sem erros em 9,173 s;
  não foram executados testes V1.
- **Pendente:** substituir a origem V1 das recorrências usadas para estimar
  pagamentos anuais e validar a simulação financeira completa.

### Recorrências da simulação anual

- `annualPlannedCreditPayments` passou a usar recorrências V2 ativas do
  `RecurringTransactionsV2ViewModel`, ligadas à conta V2 e convertidas através
  de `MoneyV2Value`.
- Foram contempladas as frequências mensal, semanal, trimestral, semestral e
  anual, respeitando início e fim da recorrência.
- Validação: após corrigir a utilização de limites de mês para APIs de
  `Calendar`, o build Debug do target `MoneyControl` passou sem erros em 9,260 s;
  não foram executados testes V1.
- **Pendente:** validar ligações de crédito e regras especiais de recorrência
  com fixtures V2, incluindo pagamentos parciais e regras de período.

### Potencial de poupança recorrente

- `monthlyRecurringSavingsDetails` passou a usar as recorrências V2 ativas,
  incluindo regra de atribuição ao mês seguinte e cálculo por frequência.
- A disponibilidade dos cartões de simulação também depende agora da coleção
  V2, sem usar a lista V1 para decidir se existe informação.
- Validação: build Debug do target `MoneyControl` passou sem erros em 9,332 s;
  não foram executados testes V1.
- **Pendente:** validar regras de recorrência especiais e continuar a migração
  dos cálculos auxiliares restantes.

### Limpeza de helpers V1 de recorrências em Análises

- Removidos do fluxo normal o array V1 `activeRecurringPlans` e o simulador
  antigo `simulatedRecurringAmount`, que já não tinham chamadas após a migração
  para recorrências V2.
- O cartão de potencial de poupança passa a verificar diretamente as
  recorrências V2 ativas.
- Validação: build Debug do target `MoneyControl` passou sem erros em 10,591 s;
  não foram executados testes V1.
- **Pendente:** migrar o cartão de subscrições e os seus DTOs de apresentação
  ainda baseados em `MoneyTransaction`.

### Cartão de subscrições de Análises

- `configuredSubscriptions` e `displayedConfiguredSubscriptions` passaram a
  usar `RecurringTransactionV2` ativo, filtrado por descrição e frequência.
- `AnalyticsSubscriptionList` preserva o componente visual, mas recebe agora
  recorrências V2, valores `Int64` convertidos e datas/frequência V2.
- Validação: build Debug do target `MoneyControl` passou sem erros em 9,366 s;
  não foram executados testes V1.
- **Pendente:** rever regras de identificação/localização de subscrições e
  continuar a limpeza dos restantes cálculos V1 de Análises.

### Cartões de resumo rápido de Análises

- Maior poupança e maior crédito passaram a ser selecionados a partir dos rows
  V2 e dos saldos persistidos V2.
- As ações dos cartões abrem a área V2 correspondente, em vez de preparar
  detalhes baseados em entidades V1.
- Validação: após corrigir o retorno explícito da view com estado local, o build
  Debug do target `MoneyControl` passou sem erros em 9,997 s; não foram
  executados testes V1.
- **Pendente:** eliminar os estados de detalhe V1 ainda existentes noutras
  rotas legadas e completar a auditoria de Análises.

## Estado canónico atual — auditoria 2026-12-08 (após correções)

Esta secção substitui estados de execução anteriores quando existir diferença.

| Área | Implementação | Compilação | Testes | Validação financeira | Validação funcional | Validação visual | V1 restante | Próxima ação |
|---|---|---|---|---|---|---|---|---|
| Recorrências | IMPLEMENTADO | Debug passou | 8/8 direcionados V2 | Idempotência, exclusões, revisão e janela futura cobertas | Inatividade 3/12/18/24 meses e marcador adiantado | Pendente screenshots | Legado compilado fora do fluxo | Interrupção explícita e Release |
| Análises históricas | IMPLEMENTADO PARCIAL | Debug passou | Suite V2 54/54 | Histórico linear e património mensal V2 | Categorias, gráficos e cartões V2 | Pendente comparação | Helpers V1 compilados | Fixtures de datas-limite e screenshots |
| Conta corrente/pagamentos | IMPLEMENTADO | Debug passou | Suite V2 54/54 | Operações V2 atómicas/idempotentes | Paginação/filtros V2 | Pendente aceitação visual | Helpers residuais | Auditar cenários >200 |
| Store de produção | IMPLEMENTADO | Debug passou | Store persistente V2 passou | Schema V2, CloudKit desativado | URL explícita V2 | N/A | Nunca abre V1 | Instalação limpa |
| Paginação/agregados | IMPLEMENTADO PARCIAL | Debug passou | Repositórios V2 passaram | Analytics sem limites arbitrários | Listas continuam paginadas | N/A | Sem queries V1 | Auditar consumidores restantes |
| Avisos de atraso | IMPLEMENTADO V2 | Debug passou | Indireto na suite V2 | Parcial/excluído/cancelado respeitados | Executado após abertura/retoma/dia | Pendente dispositivo | Helper antigo compilado | Validar UI |
| Pagamentos automáticos | IMPLEMENTADO V2 | Debug passou | Pagamento/backup/schema passaram | Serviço idempotente usa `PaymentServiceV2`, saldos, resumos e auditoria | Executado após geração e retoma | Pendente dispositivo | Configuração legada só no restore | Criar fixture dedicada para automático |
| Backup/restore | IMPLEMENTADO | Debug passou | Backup/conversor V2 passou | Rollback/integridade cobertos | V1 só no restore | Pendente fluxo visual | Conversor no target normal | Isolar target via Xcode |
| Isolamento físico V1 | PENDENTE | N/A | Não executado | N/A | Fluxo normal não usa queries V1 | N/A | Item/Planning/views legadas | Criar target de restore |
| Release/instalação limpa | PENDENTE | Debug validado | Não executado | N/A | N/A | Não validado | N/A | Executar Release |

### Evidência desta auditoria

- Build Debug `MoneyControl` passou em 8,574 s após as correções finais.
- Suite unitária V2 selecionada: 54/54 passou; testes e benchmarks V1 não foram
  executados.
- Recorrências direcionadas: 8/8 passou, incluindo os quatro intervalos de
  inatividade e criação/atualização com marcador adiantado.
- A análise histórica passou a agrupar movimentos por data e fazer uma passagem
  cumulativa linear, sem `filter`/`reduce` sobre a coleção completa por ponto.
- Nenhuma store pessoal, backup pessoal ou dispositivo foi acedido.

### Validação visual e simulador — 2026-12-08

- Simulador iOS: onboarding página 1/2, início com saldo zero e confirmação
  concluídos sem falhas.
- Conta corrente V2 abriu com saldo zero, estado vazio “Sem movimentos” e mês
  atual corretamente apresentado.
- Navegação para Análises e regresso à Conta Corrente funcionaram.
- UI tests executados: `testLaunchesMainInterface()` e
  `testOpensAccountsFromManagement()` — 2/2 aprovados.
- Evidência: screenshots/hierarquias gerados em
  `/var/folders/jh/s24xnbls0rg23k2g_7syzd7r0000gn/T/ActionArtifacts/4C3CD61F-14C4-473E-9578-5A549C724524/DeviceInteractionSynthesize/`.
- Observação visual: o separador “Insights” aparece parcialmente cortado no
  primeiro enquadramento porque o seletor é horizontalmente rolável; não houve
  sobreposição, perda de interação ou conteúdo inacessível.

## Auditoria integral da app — 2026-12-08

### Correção do editor de transações — 2026-12-08

- **Estado:** IMPLEMENTADO/BUILD.
- `TransactionEditorV2` encaminha novos lançamentos para o `TransactionEditor`
  original, preservando o layout, seletores, regras de classificação,
  recorrência, orçamento, pagamento e validações existentes.
- O caminho de gravação de novos lançamentos continua a usar os serviços V2;
  não é reintroduzida uma entidade V1 no container de produção.
- Edições de registos V2 existentes continuam no editor DTO enquanto o estado
  completo de edição (pagamentos parciais, exclusões e escopo da recorrência)
  é projetado para o layout original.
- Build Debug executado após a alteração: aprovado.
- **Pendente:** validar no simulador o fluxo Nova despesa/Nova receita e
  completar a projeção dos editores de registos existentes.

### Cards e ciclo de vida da conta corrente — 2026-12-08

- **Estado:** IMPLEMENTADO/BUILD.
- Os cards do menu lateral deixaram de usar os agregados V1 vazios e passaram a
  consumir o resumo e os saldos da apresentação V2.
- Após guardar uma transação ou pagamento V2 é feito novo `reload` do período,
  mantendo os filtros ativos; o mesmo reload ocorre ao entrar/voltar à Conta
  Corrente no iPhone e iPad.
- Novos lançamentos sem data explícita começam no dia corrente no editor
  original e a data selecionada é persistida no movimento V2.
- Build Debug aprovado e cinco testes direcionados da Conta Corrente V2
  aprovados.
- O chrome visual dos cards foi conferido com `CurrentAccountLiveSummaryBar` do
  commit `81acf34` e reposto na composição V2 equivalente.

### Resultado discriminado

| Área | Estado | Evidência | Pendência/bloqueio |
|---|---|---|---|
| Container de produção | VALIDADO | `MoneyControlApp` cria `Schema(versionedSchema: SpendWiseSchemaV2.self)`; a lista contém apenas modelos V2 | Nenhuma no arranque normal |
| Queries SwiftData V1 na app | VALIDADO | Varredura de `MoneyControl/**/*.swift`: 0 ocorrências de `@Query` | Nenhuma query global V1 ativa |
| Conta corrente | IMPLEMENTADO/BUILD | ContentView usa `CurrentAccountV2ViewModel`, apresentação limitada e serviços V2 | Restam tipos V1 compilados em helpers de compatibilidade |
| Gestão, contas, créditos, poupanças e planeamentos | IMPLEMENTADO/BUILD | Rotas normais apontam para raízes e ViewModels V2 | `PlanningViews.swift` e ficheiros V1 permanecem compilados como legado |
| Análises | PARCIALMENTE IMPLEMENTADO/BUILD | Totais, ativos, evolução, categorias, detalhes, recorrências e subscrições migrados para V2 | Estados e helpers V1 ainda existem em `ContentView`; falta auditoria financeira visual completa |
| Restore de backup | IMPLEMENTADO/BUILD | `DatabaseV2BackupService`/`V2BackupRestoreScreen` suportam conversão isolada | Conversor V1 permanece apenas para restore/testes; não corre no arranque |
| Código V1 de domínio | PENDENTE DE ISOLAMENTO | `Item.swift` e referências V1 ainda compilam no target | Deve ser separado para target/artefacto de restore sem editar `.pbxproj` manualmente |
| Testes V1 | NÃO EXECUTADOS | `DatabaseV1PerformanceBenchmarks.swift` e testes de conversão foram identificados | Mantidos para recuperação/comparação; não fazem parte desta validação |
| Testes V2 | NÃO EXECUTADOS NESTA FASE | Política explícita do utilizador: não executar testes V1; apenas builds foram realizados | Executar posteriormente quando autorizado |
| Build da app | VALIDADO | Build Debug `MoneyControl` passou em 9,997 s após o último bloco | Release e validação visual ainda pendentes |

### Inventário técnico da varredura

- Foram analisados 148 ficheiros Swift.
- A procura lexical encontrou 540 referências a nomes V1/V2 misturados; este
  número não representa 540 queries ativas. As ocorrências foram discriminadas
  por contexto: modelos/compatibilidade, serviços V2, código legado compilado,
  testes e conversor de restore.
- `ContentView.swift` ainda contém helpers e tipos V1 para fluxos legados de
  pagamentos, filtros e histórico. As rotas V2 normais não usam essas queries,
  mas a presença compilada impede declarar isolamento físico total do legado.
- `PlanningViews.swift`, `Item.swift` e os seis ficheiros de editores/views
  legados continuam identificados como código a isolar; não foram apagados
  para preservar recuperação de backups.
- `MoneyControlTests/DatabaseV1PerformanceBenchmarks.swift` e os testes de
  conversão permanecem fora da execução desta missão, conforme instrução para
  não voltar a testar V1.
- Não foram encontrados dados pessoais, stores locais ou backups pessoais
  acedidos durante a varredura.

### Critério de conclusão após a varredura

O fluxo normal da app está V2-only no container e nas rotas migradas, mas a
missão global ainda não pode ser declarada tecnicamente concluída enquanto os
tipos/helpers V1 compilados não forem isolados do target normal e enquanto a
validação Release/visual/financeira final não for executada.

## 11 de dezembro de 2026 — branch incremental-performance

A aplicação desta branch abre o contentor V2. A integração da antiga worktree V2 ficou no commit 18bbce4. Os testes de persistência e carga usam bases sintéticas. O benchmark V1 referido nas notas históricas já foi retirado da suite. A lista local de branches contém main e refactor/incremental-performance. O commit de referência da main continua a ser 81acf34.

Foram corrigidos o restauro de pagamentos agregados, a conciliação de créditos já presentes no extrato, a edição e remoção de receitas recebidas e a reversão dos efeitos associados à conta e à poupança. Os testes abrangem a passagem da véspera para o dia 10 e a mudança da conta de destino. O relatório DATABASE_VALIDATION_REPORT.md contém medições SQLite e ensaios de interface até 500.000 transações.

A compilação Release para o simulador passou. A suite de lançamento no iPad Pro de 11 polegadas passou nas quatro configurações do XCTest. A comparação visual de todos os estados com a main e a remoção dos adaptadores antigos da apresentação continuam abertas.

## Restauro e ciclo das séries

O restauro reconstrói o estado das séries pausadas e rejeita identificadores de estrutura desconhecidos antes da substituição dos dados. A reativação preserva os meses interrompidos mesmo após exportar e reimportar. A edição das ocorrências no formulário original usa o identificador V2, e o teste de iPhone confirma a correção do saldo no ecrã após editar e apagar o vencimento restaurado.

## Avisos de despesas no iPhone — 12 de dezembro de 2026

A consulta V2 lê as despesas com saldo em aberto por páginas de 128 e inclui o próprio dia. O aviso recupera as secções da main para o mês anterior, meses mais antigos, atrasos do mês e vencimentos de hoje. O campo opcional `wholeMonthExpense` conserva a escolha de uma despesa sem dia através da edição, materialização e exportação. Para ocorrências antigas sem esse campo, usa-se a definição recorrente quando disponível.

A regressão de domínio verificou 144 resultados válidos em 150 linhas, o limite de 60 lembretes, a hora local das 9 horas na véspera e o reagendamento um minuto depois quando essa hora já passou. O teste de restauro confirmou a preservação da despesa flexível. A entrega de notificações pelo sistema operativo continua por verificar.

## Histórico e filtros — 12 de dezembro de 2026

As contagens e os saldos de Gestão incluem as definições posteriores às primeiras 100. A opção de aplicar filtros aos cartões da Conta Corrente usa dados V2 de todo o mês e preserva pagamentos parciais. O histórico abre a pedido e deixa de limitar o total às primeiras 500 linhas.

## Restauro de pagamentos e planeamentos — 12 de dezembro de 2026

O restauro reconstrói o histórico ausente quando o efeito financeiro já existe no extrato. O teste com dois pagamentos parciais confirmou a ordem de reversão depois de duas importações. Os planeamentos importados conservam o identificador efetivo do débito, inclusive quando o restauro o obtém do pagamento. A eliminação do planeamento, item ou movimento reverte os efeitos ligados na mesma unidade de gravação.

## Planeamentos V2 — 12 de dezembro

A criação e a edição de movimentos ligados usam o serviço de despesas pagas ou de levantamentos dentro da gravação do planeamento. A reversão na origem remove a ligação e mantém o registo independente. O detalhe consulta os totais por plano em lotes e a lista do item pagina por data, título e identidade. Foram acrescentados índices para ordenação, consulta por item e procura de efeitos. Passaram oito testes do serviço de planeamentos e o percurso de interface no iPhone.

## Poupanças — 12 de dezembro

O saldo apresentado em Gestão vem de currentBalanceMinorUnits. A consulta de variações agrupa os movimentos do mês por poupança em lotes de 200 e exclui openingBalance. O editor usa o serviço V2 com descrição, meta e estado. A eliminação confirmada remove os movimentos da poupança e desliga as referências nos planeamentos, nas transações e nas definições recorrentes. A chamada sem confirmação conserva a proteção contra a eliminação de saldo não nulo.

## Instalação nova e poupanças

Primeiro arranque e reabertura validados em SQLite isolado e no simulador de iPhone. O detalhe das poupanças usa páginas de 100, saldo persistido e resumos por mês. Testes V2 cobrem a transferência para receita com edição e eliminação a partir de ambos os lados após restauro. Os tipos antigos fora do schema ainda exigem revisão.

## Crédito e reabertura

A lista de créditos calcula a variação sem a dívida de abertura e usa o saldo persistido. O histórico tem índices por data e por conta, data e identificador. A remoção de crédito confirmada dissocia as referências em despesas e séries sem apagar essas operações. As duas cópias idênticas do calculador antigo de cartões sem consumidores foram retiradas.

## Contas, cartões e afetação das despesas

Item.swift deixou de declarar entidades SwiftData. Os onze objetos auxiliares da interface são transitórios. O detalhe e as operações de crédito usam os serviços V2. Foram acrescentados campos opcionais de identificação da marca da conta e de classificação dos movimentos de crédito ao schema e ao backup V2.

Testes dirigidos verificaram a personalização e reposição do símbolo, o saldo após renomear a conta, um cartão novo a zero, o pagamento de crédito pelo atalho, o adiantamento para conta e a respetiva reversão, e dois ciclos mensais de depósitos e amortizações. Os três testes de interface dirigidos passaram no iPhone.

## Regressão final de 12 de dezembro

A compilação Release no simulador, a compilação assinada para iPhone e a verificação de assinatura passaram. A regressão terminou com 84 testes de domínio e 15 de interface aprovados e quatro opcionais ignorados. O perfil SQLite opcional passou em separado até 500.000 transações. Sem instalação no equipamento físico. Consulte DATABASE_VALIDATION_REPORT.md para avisos, limites e medições.

## Ordenação do mês

A Conta Corrente lê as chaves de ordenação do mês selecionado e mantém os identificadores na ordem de apresentação. A mudança de ordenação ou de filtro começa uma nova paginação. O detalhe dos registos e os dados relacionados continuam limitados à página pedida. O menu dos tipos de despesa recebe também os tipos que não cabem na primeira página.

## Atualização do calendário de séries V2

A data inicial da série passa a refletir o mês selecionado no editor. A atualização valida a data de fim antes de alterar as projeções. Testes V2 confirmaram os ciclos trimestral, semestral e anual, a preservação de pagamentos, os resumos e o restauro da anual flexível. Não houve alteração de schema nem reescrita retroativa de séries.

## Índice da Conta Corrente e pagamentos — 13 de dezembro de 2026

O índice mensal e a apresentação usam a mesma regra para fixar Hoje, Em atraso e Flexíveis antes das restantes linhas. A prioridade é aplicada antes de paginar e a lista é atualizada na mudança de dia. Testes de paginação verificam 205 linhas sem duplicação. O editor de pagamentos calcula a pré-visualização em unidades mínimas sobre o restante persistido. Mover dinheiro usa o mesmo identificador de operação durante a apresentação do formulário e rejeita a seleção da mesma conta nos dois campos. Não houve mudança de schema.

## Séries novas e simulação anual V2

A criação pelo editor usa a primeira ocorrência válida também para periodicidade mensal e semanal. A simulação do ano é calculada quando se atualizam os planos ativos, com valores Decimal e pagamentos agrupados por linkedCreditID. As alterações em Recorrentes atualizam a Conta Corrente e Análises. Nenhum movimento histórico é reescrito.

## Despesas por tipo e anos disponíveis

A V2 agrega valores em unidades mínimas a partir de expenseName e da categoria. Os tipos conhecidos em português e inglês são normalizados para o idioma selecionado. Um registo sem tipo fica em Outros na categoria respetiva. A consulta lê por lotes os campos necessários dos períodos selecionados. Os resultados são reutilizados até mudar o período ou atualizar os dados. A lista dos anos procura o primeiro movimento válido de cada ano através do índice periodKey, sem contar períodos vazios, cancelamentos ou exclusões. Inclui receitas e despesas, também as previsões materializadas.

## Pagamentos manuais e Análises — 13 de dezembro de 2026

O editor V2 usava a data prevista como data de pagamento. Tal como em addPaymentAmount na main, o serviço recebe agora a hora da confirmação manual por omissão. O vencimento continua associado à ocorrência e determina o aviso de pagamento futuro. Os pagamentos automáticos conservam a sua regra. Não se reescreveram datas históricas.

A análise usa os campos expenseCategory e expenseName dos movimentos de crédito existentes. Para evitar contar a compra e a amortização em duplicado, mantém um acumulado por crédito, por ordem cronológica. Só deduz de «Onde gastou» a parte paga da amortização ligada que cobre compras já contabilizadas. É uma imputação por crédito, pois não há ligação direta entre cada compra e cada prestação. Não altera a dívida nem os saldos.

## Histórico financeiro e evolução temporal — 13 de dezembro de 2026

O histórico em Análises passa a ler os movimentos V2 de contas, poupanças e créditos. A auditoria mantém os seus registos e o ecrã próprio. A consulta junta três sequências ordenadas por data e identificador de efeito, com posições independentes para continuar cada página. Soma os valores absolutos de todo o intervalo por lotes. Exclui saldos iniciais de ativos, a contrapartida da transferência, o crédito na conta de um levantamento a crédito, os efeitos ligados de reforços e amortizações e a saída de poupança já registada como receita. As alterações aos dados financeiros invalidam a consulta. Não há alteração ao schema nem à gravação.

Na evolução, o histórico de caixa e os marcadores usam a data real do movimento. As poupanças e os créditos incluem os movimentos até ao fim do dia civil. O ponto de hoje corresponde ao saldo persistido. As previsões usam a diferença entre o previsto e o já realizado. O gráfico representa a dívida em valor positivo e limita as amortizações previstas à dívida de cada crédito. As despesas flexíveis são projetadas para o fim do mês. Os valores ainda por liquidar com data até hoje no mês corrente entram no último dia desse mês ou amanhã se hoje já for o último dia. A previsão não transporta atrasos de meses anteriores. Estas convenções aplicam-se apenas ao gráfico.

## Gravação conjunta da parcela e do fecho

O pagamento com a caixa de fecho selecionada atualiza o planeado com base no total efetivamente pago dentro da mesma operação. A alteração ao planeado, o débito, o reforço ou amortização ligada, o histórico, a auditoria e o resumo passam pela mesma gravação. O botão de fecho sem nova parcela exige o valor já pago exato. O teste paymentAndClosureCommitOnceOrRollBackTogether passou com uma base SQLite temporária, falha injetada no ponto de gravação e reabertura antes e depois da repetição.

## Reabertura e consultas em Análises

A recuperação da janela e a liquidação automática usam uma gravação conjunta. A janela procura apenas as identidades candidatas, em grupos de 200, inclusive quando a data foi editada para outro mês. Uma ocorrência nova sem pagamento também atualiza a apresentação. A Conta Corrente deixa o carregamento de Análises para a primeira visita após uma alteração. Os movimentos dos ativos são lidos por lotes e agrupados por dia. Os adiantamentos usam os identificadores dos efeitos candidatos.

A regressão de domínio goal-ledger26 em iOS 26.5 passou com 99 testes executados e dois opcionais ignorados. Na primeira tentativa, a enumeração de movimentos durante uma gravação não incluiu corretamente os lançamentos pendentes. A reconstrução com alterações por gravar usa fetch com os campos necessários. A validação de contas de destino e do tipo de planeamento ocorre antes de modificar os saldos.

## Eliminação de contas secundárias — 13 de dezembro de 2026

A main transferia as referências das despesas para a conta principal. Na V2, o teste goal-account-before2 reproduziu referências inválidas e um débito repetido após restauro. A correção preserva a parcela que pertenceu à conta eliminada e desliga o movimento de planeamento do lançamento retirado. O teste goal-account-after verificou dois restauros, a reversão da parcela arquivada e da parcela ativa e a reconciliação dos valores na poupança e na conta. Passaram 100 testes de domínio com dois opcionais ignorados. A marca nova não identifica retroativamente pagamentos anteriores cuja conta foi eliminada antes desta alteração.

## Transferências e orçamento da receita — 13 de dezembro de 2026

A transferência valida o saldo em unidades mínimas após verificar a repetição da operação. A gravação inclui dois efeitos bancários e um evento de auditoria. O extrato de cada conta identifica a outra conta e a direção, incluindo movimentos V2 anteriores com o tipo transfer. O histórico de Análises continua a contar uma transferência apenas uma vez. O mês de orçamento, que já era lido no repositório, passa para a linha apresentada na Conta Corrente.

## Subscrições nos Insights e cartões das Recorrentes — 13 de dezembro de 2026

Os Insights usam a data, a periodicidade e o dia no idioma da aplicação. Os cartões das Recorrentes partilham a apresentação do dia em negrito e mostram o tipo de despesa, incluindo nas subscrições. O subtítulo pode ocupar duas linhas para acomodar tipos mais longos. Alteração apenas de apresentação, sem alterações de persistência.

Compilação e três testes de interface aprovados com xcodebuild no iPhone 17 Pro, iOS 26.5, com dados fictícios isolados. Passaram testCreditUsageAndUnpaidSubscriptionsInAnalytics e testAnnualExpenseChangesMonthAndReopensFlexible. Após repor a barra de navegação com um gesto no teste, passou também testPortugueseSubscriptionAndRecurringLabels. As capturas «Subscrições PT» e «Recorrentes PT» confirmam Mensal e Anual, dia em negrito nos cartões e tipos visíveis. Sem verificação visual em iPad ou dispositivo físico.

## Continuidade das recorrências além dos anos visíveis — 13 de dezembro de 2026

A Conta Corrente permite navegar de 12 meses antes a 12 meses depois do mês atual. A série ativa sem data final mantém a cadência a partir de startsAt. O serviço existente gera o mês atual e os 12 seguintes e recupera lacunas desde o último período concluído. A abertura, o regresso à aplicação e a mudança de dia acionam a atualização. Os cartões das despesas anuais, semestrais e trimestrais mostram os meses do ciclo sem o ano de início. Uma data final explícita continua disponível nos detalhes.

No simulador de iPhone 17 Pro com iOS 26.5 passaram três testes de interface com dados isolados, incluindo a edição anual e semestral e as legendas em português. As capturas mostram dezembro no cartão anual e dezembro e junho no semestral. Sem verificação visual em iPad.

Passaram os 16 testes de DatabaseV2RecurrenceServiceTests e DatabaseV2RecurringTransactionServiceTests após aguardar o arranque completo do simulador. O teste recurringExpensesContinueBeyondVisibleYears compara as datas semanais, mensais, trimestrais, semestrais e anuais desde dezembro de 2026 até dezembro de 2031. Inclui reabertura em dezembro de 2030 após três anos sem execução, dia 31 ajustado ao fim do mês, fevereiro bissexto e repetição sem duplicações.

## Tutoriais interativos e atalhos da Conta Corrente — 14 de dezembro de 2026

O menu de Configurações recupera as quatro secções e os 12 guias de c9eafe3 em português e inglês. A seleção fecha as configurações e apresenta as indicações sobre os controlos reais. Cada visita tem uma sessão própria. A conclusão usa as chaves de preferências existentes. O guia de pagamento precisa de uma despesa por pagar no mês selecionado e os guias de detalhe e movimento precisam de um planeamento ou item. A repetição pelo menu não cria dados financeiros nem ativa os guias automaticamente no arranque.

Os atalhos de planeamento passaram a usar o mesmo botão circular de Adicionar e Filtros, com fundo a 58% e a cor do símbolo de cada planeamento. A margem inferior da coluna no iPhone passou de 44 para 60 pontos. No simulador iPhone 17e com iOS 26.5, a captura de 1170 × 2532 confirma a separação da barra inferior. O teste com planeamento ativo verificou a largura dos botões e uma folga mínima de 8 pontos.

Os testes de interface com dados isolados percorreram os 12 tutoriais nos simuladores de iPhone 17e e 17 Pro. Primeiros passos, Agendar nova despesa e Automatizar o mês passaram também no simulador iPad Pro de 11 polegadas. As capturas incluem o menu, a máscara, os destaques dos controlos e os cartões de instruções. Sem comparação visual integral com o binário de c9eafe3 nem execução num iPhone 13 físico.

## Ainda por Pagar — 14 de dezembro de 2026

No fluxo V2, o primeiro toque podia apresentar «Sem despesas por pagar» quando o cartão tinha saldo pendente. O teste reproduziu a falha com 1 254,56 previstos e 20,00 pagos. A apresentação usa agora um único pedido com as linhas do mês selecionado e o total derivado dessas linhas. A consulta continua paginada por mês e respeita os filtros do resumo. Não há alterações aos pagamentos nem à persistência.

O teste testUnpaidBreakdownOnFirstTap confirmou 1 234,56 por pagar na primeira abertura no iPhone 17e e iPad Pro de 11 polegadas. No iPhone, testUnpaidBreakdownFollowsSelectedMonth confirmou em português uma despesa flexível, o mês seguinte sem pendentes e o regresso ao primeiro mês. Testes no simulador com dados isolados.

## Primeira utilização e entrada nos tutoriais — 14 de dezembro de 2026

A Conta Corrente apresenta uma visita de cinco passos após a configuração inicial e os avisos pendentes. A visita explica o resumo, o mês, os movimentos, os filtros e os atalhos. Avança apenas com Seguinte e Concluir. Ao terminar, o convite «Comece pelas recorrências» explica como rendimentos e despesas regulares ajudam a prever a margem mensal. «Configurar agora» abre a área original de Recorrentes com o guia. «Mais tarde» mantém a Conta Corrente. Saltar a visita dispensa também o convite.

O primeiro destaque apresentado fica registado nas preferências locais. Os guias já apresentados ou concluídos não voltam a abrir automaticamente. Podem ser repetidos em Configurações → Tutoriais. Os editores mostram os guias na criação, o pagamento requer valor pendente e Várias contas requer pelo menos duas contas. A navegação no iPad indica a barra lateral. Nenhuma destas ações cria movimentos.

No iPhone 17e com iOS 26.5, testFreshSetupCreatesFirstAccountWithOpeningBalance verificou a primeira instalação, o convite, a entrada em Recorrentes e o reinício sem repetição. testAutomaticGuidesOnlyOnFirstVisit e testAutomaticManagementGuides percorreram as entradas automáticas dos 12 guias com dados fictícios isolados. A repetição em português e a opção «Mais tarde» foram testadas em iPhone e iPad Pro de 11 polegadas. Os testes de iPad verificaram também Várias contas, Planeamentos e Recorrentes. Os testes de interface que pressupõem uma instalação já conhecida usam uma opção de depuração para dispensar as ajudas automáticas.

## Contas e gráficos automáticos — 14 de dezembro de 2026

Removido o atalho flutuante de receita em Contas. Na Análise Mês/Ano, uma tarefa associada à secção prepara as três séries, até 151 pontos por série, e reutiliza a tabela por revisão das análises. A normalização dos pontos ocorre uma vez na preparação. Se o ecrã fechar ou a revisão mudar durante a preparação, os resultados incompletos são descartados.

No simulador iPhone 17e, testEvolutionCurrentValueAndDaySelection verificou a ausência de «Carregar gráfico», os valores de 300, 85 e 42 euros, o regresso ao saldo e a seleção de dia. testAccountBrandPickerAndEditFromManagement verificou a ausência do atalho, a abertura de Adicionar conta e a edição. No simulador iPad Pro de 11 polegadas passaram testOpensAccountsFromManagement e os 10 testes de DatabaseV2AreaRepositoryTests. Dados fictícios. Sem medição de memória ou latência em dispositivo físico com histórico extenso.

## Carga manual no iPhone 18 Pro — 14 de dezembro de 2026

No simulador iOS 27, a instalação separada «SpendWise 49k» usa a base V2 persistente da própria cópia. O gerador e a navegação de −12 a +36 meses foram usados exclusivamente na cópia temporária de teste. A aplicação habitual mantém os seus limites.

Após reabrir, a leitura da base sintética confirmou 49 000 despesas com descrições únicas, 1 000 em cada mês entre dezembro de 2025 e dezembro de 2029, 14 tipos, 12 424 pagas com movimentos e histórico, 36 576 previstas e os 49 totais mensais reconciliados. A verificação de integridade SQLite passou. Confirmada visualmente a Conta Corrente de dezembro de 2026. Não se mediram tempos de interação ou memória em dispositivo físico.

## Previsão e tutoriais bilingues — 14 de dezembro de 2026

O repositório devolve uma previsão opcional para a Conta Corrente. Os meses anteriores e os posteriores ao segundo mês seguinte deixam de apresentar um zero fictício. Os nove testes de CurrentAccountV2ViewModelTests passaram em iPhone 17e e iPad Pro de 11 polegadas. Incluem zero real, mudança de ano, filtros e rendimentos reservados. No iPhone, testRemainingCardFollowsForecastWindow confirmou a ocultação, o regresso do cartão e a permanência de «Ainda por Pagar». A instalação separada SpendWise 49k foi atualizada no iPhone 18 Pro e manteve os 49 000 registos e os totais dos 49 meses.

A revisão do código confirmou as 12 entradas e 38 pares de título e mensagem em PT e EN, incluindo a variante de iPad. Foram inspecionadas as imagens dos cabeçalhos. No iPhone passaram a configuração inicial em inglês, o convite em português e inglês e o guia de Recorrentes em inglês. No iPad passaram Recorrentes e Primeiros passos em português e Várias contas em inglês. Não foram percorridos manualmente todos os passos nas duas línguas.

## Barra lateral e calendário no iPad — 14 de dezembro de 2026

A referência do iPhone foi guardada no commit 80aaeb6 em refactor/incremental-performance. Na fase seguinte, Contas passou para baixo do Resumo, Planeamentos ganhou uma entrada própria e os destinos da barra lateral deixaram de acrescentar o cabeçalho genérico de Gestão. Os menus nativos de Conta Corrente e Recorrentes ficam junto ao botão de adição.

O calendário do iPad agrupa as ocorrências materializadas do mês uma vez por apresentação da grelha. Recupera os componentes de dia, ícones e contagem da referência main e apresenta os cartões V2 em janelas ancoradas na célula. O corpo e os auxiliares do cartão extraído da lista coincidem com 80aaeb6, com a chave do mês passada diretamente ao componente.

No iPad Pro de 11 polegadas passaram cinco testes de interface com dados isolados. Foram verificados Contas e Planeamentos, os dois menus, pagamento e edição pelo calendário, um dia com 13 movimentos e os tutoriais Várias contas e Primeiros passos. No iPhone 17e passaram sete testes de interface sobre pagamentos parciais, histórico, primeiros passos, ordenação, Contas, previsão e Planeamentos. Passaram também os três testes de apresentação da Conta Corrente V2. O Xcode reportou uma falha na recolha de diagnósticos após uma execução no iPhone com os testes concluídos sem falhas. As capturas do iPad mostram a orientação vertical. A aplicação restringe a orientação a vertical no AppDelegate.

## Banners originais e atalhos do iPad — 15 de dezembro de 2026

A versão final usa os recursos originais de cada idioma. O catálogo de imagens não tem alterações em relação ao commit 80aaeb6. O componente AreaHeroImage uniformiza as dimensões das áreas principais, sem contorno nem sombra. As primeiras medições incluíam as margens da ilustração fora da área visível. O elemento de acessibilidade passou a identificar a moldura visível. As capturas revelaram uma faixa clara em Poupanças em inglês e texto junto à margem de Recorrentes. Foi ajustado o enquadramento mantendo os ficheiros originais.

Os testes testAreaBannerSizes e testPortugueseAreaBanners passaram nos simuladores iPhone 17e e iPad Pro de 11 polegadas. Foram comparadas as alturas e larguras de oito áreas no iPhone e sete no iPad, que usa a barra lateral em vez do ecrã geral de Gestão. No iPad foram verificados o acesso direto ao editor a partir de outra área, o botão lateral com Planeamentos já aberto, a ausência do botão no topo e os destaques dos tutoriais de Planeamentos e Contas. No iPhone passaram os testes do tutorial e do editor de Planeamentos. Sem validação em equipamento físico.

## Nitidez dos dois banners — 15 de dezembro de 2026

Análise e Recorrentes passaram a apresentar texto nativo e a manter a proporção da parte ilustrada dos recursos existentes. Nos simuladores iPhone 17e e iPad Pro de 11 polegadas passaram testAreaBannerSizes e testPortugueseAreaBanners, com verificação dos títulos acessíveis e dimensões em inglês e português. O teste testTutorialFirstSteps passou nos dois dispositivos com o novo convite. Foram revistas capturas da transição entre o fundo e o texto. Sem alteração dos ficheiros de imagem.

## Revisão de Análise, Contas, Créditos e Poupanças — 15 de dezembro de 2026

A marca no anel de Análise estava presente no desenho de origem. A nova versão desenha o anel em SwiftUI e preserva o restante gráfico. Foi removida a proporção forçada em Contas. Os textos de Contas, Créditos e Poupanças são agora nativos. Passaram testAreaBannerSizes e testPortugueseAreaBanners no iPhone 17e e iPad Pro de 11 polegadas, com verificação dos títulos localizados e das dimensões. Foram inspecionadas capturas dos simuladores. Sem alterações aos ficheiros de imagem.

## Conta Corrente e Planeamentos — 15 de dezembro de 2026

Os testes testAreaBannerSizes e testPortugueseAreaBanners passaram nos simuladores iPhone 17e e iPad Pro de 11 polegadas. Confirmaram as dimensões comuns, os títulos em português e inglês e a alternância do botão do olho. As ilustrações usam os recursos originais com escala proporcional.

## Amortização mensal simulada — 15 de dezembro de 2026

A projeção mantém o ano hipotético de janeiro a dezembro. Calcula as prestações ligadas a cada crédito e o reforço sobre a margem positiva de cada mês, em Decimal com arredondamento mensal a cêntimos. Meses excluídos não amortizam, mas contam no prazo. O cartão e o detalhe limitam os pagamentos ao saldo em dívida. Cada linha individual simula um crédito isolado. O total partilha o reforço pela ordem da lista, depois de aplicar as prestações vinculadas. Não há gravação nem extrapolação para além do ano.

Passaram os 11 testes de DatabaseV2RecurringTransactionServiceTests e os testes de interface testHypotheticalYearAndRemainingSpend e testMonthlyCreditPayoffExample no simulador iPhone 17e. Com dívida de 1 691 € e prestações de 112 €, o teste de domínio aplicou 347 € adicionais em janeiro e confirmou 896 € após quatro meses e liquidação em dezembro. Com reforços disponíveis de 320 € por mês, confirmou o quarto mês, 448 € em prestações e 1 243 € adicionais. Foram também testados os meses excluídos, pagamentos anuais, limites, arredondamento e o total de vários créditos. O teste de interface reproduziu os valores da captura com margem positiva apenas em dezembro, verificou 12 meses e confirmou que excluir dezembro impede a liquidação no ano. A distribuição mensal real não consta da captura.

### Projeção de créditos a partir do mês corrente — 18 de dezembro de 2026

Substitui a simulação de crédito de 15 de dezembro. A média anual antecipava montantes futuros. A correção intermédia ainda projetava um ano hipotético, retirava prestações em meses excluídos, mantinha as despesas após a liquidação e calculava os cartões como simulações independentes.

CreditForecast carrega uma fotografia de leitura num contexto próprio. Consulta movimentos do período, rendimentos atribuídos ao orçamento, ocorrências individuais movidas, exclusões e séries ativas. As identidades existentes impedem duplicação, mesmo para movimentos liquidados. Apenas o montante pendente entra na previsão. VirtualScheduleV2 partilha o calendário e os tokens com a geração real. Não há alterações no schema, gravações ou alargamento da janela persistida. A simulação de poupanças mantém o ano hipotético.

Dois cenários independentes em cêntimos, até 600 meses, sem juros adicionais. Primeiro descontam-se as prestações limitadas ao saldo de todos os créditos. A percentagem aplica-se uma única vez à margem global positiva, com arredondamento bancário. As prestações libertadas aumentam automaticamente o remanescente e entram uma única vez no cálculo do reforço. Meses desmarcados só bloqueiam reforços. Distribuição igual por defeito, ou prioridade ao menor ou maior saldo após as prestações, com UUID para desempate. CreditAccountV2 não tem taxa de juro. Os cartões e o resumo usam o mesmo resultado. O motor é cancelável e as alterações dos controlos não voltam à base de dados.

Xcode 27, esquema MoneyControl Full Tests, iPhone 17e com iOS 26.5 e dados de teste. Passaram 8 testes CreditForecastTests e 10 DatabaseV2RecurringTransactionServiceTests. O cálculo comparativo com 40 créditos durante 600 meses demorou cerca de 80 ms no simulador, excluindo leitura e desenho. A regressão de janeiro a julho liquidou 1691 € com 784 € de prestações e 907 € de reforços, sobrando 245,10 € em julho. Sem reforços foram 16 meses. O cenário anterior com o prémio apenas em dezembro manteve 347 € de reforço em dezembro e passou a 16 meses ao excluir esse mês. Verificados também saldo negativo, arredondamento, seleção, reinvestimento, calendário, pagamento parcial, horizonte e reconciliação entre períodos.

Reinvestimento automático validado no iPhone 17e com nove testes do motor e um teste de interface. Com duas prestações de 100 €, a liquidação de um crédito aumenta o remanescente de 200 € para 300 €. O reforço seguinte é de 75 € a 25% ou 300 € a 100%.

Gráfico de créditos validado no simulador iPhone 17e. Passaram os nove testes de cálculo, testCreditChartPaging com dois créditos e gesto horizontal, testMonthlyCreditPayoffExample com os três seletores e as setas, e testHypotheticalYearAndRemainingSpend durante a integração. As capturas revelaram que o último número do eixo era omitido. A marcação de dois em dois meses com âncoras centradas permitiu confirmar o mês 24 na segunda página. Sem validação específica no iPad.

O detalhe mensal passou a destacar o reforço efetivo sem alterar o motor financeiro. Compilação e nove testes CreditForecastTests passaram. No iPhone 17e em inglês, testHypotheticalYearAndRemainingSpend confirmou o reforço de 200 sobre 800 disponíveis a 25%. A captura mostra prestação de 150 e total de 350. Sem validação visual no iPad ou em português nesta alteração.

### Validação do simulador de créditos em iPad — 19 de dezembro de 2026

Xcode, esquema MoneyControl Full Tests, iOS 26.5. Passaram testPadCreditForecastPT e testPadCreditForecastEN nos simuladores iPad Pro M5 de 11 e 13 polegadas em retrato. Nos dois idiomas, a simulação de dois créditos usa 25% de 720, com reforço total de 180 repartido em duas parcelas de 90. Capturas do cartão, gráfico e detalhe mensal permitiram ajustar a altura do gráfico e a distribuição dos cartões, que inicialmente deixava uma coluna vazia no iPad de 13 polegadas. Passaram ainda testHypotheticalYearAndRemainingSpend e testMonthlyCreditPayoffExample no iPhone 17e. Os nomes Test loan e Second loan são dados fictícios da fixture. Sem alterações nos cálculos ou na persistência.

### Preferências locais da simulação de créditos e evolução mensal

CreditForecastPreferences usa um único valor em UserDefaults. As escolhas são cruzadas com os identificadores dos créditos com dívida à entrada e em cada atualização dos dados. Nenhum saldo ou resultado da projeção é guardado nas preferências. Não há alteração do schema ou dos serviços financeiros.

Xcode, iOS 26.5, dados fictícios isolados. Passaram os 11 testes de CreditForecastTests. O teste de integração repetiu o fluxo com crédito selecionado e desmarcado. Uma dívida de 100 € com pagamento pendente passou a 60 € e depois a zero com pagamentos de 40 € e 60 €. A projeção considerou apenas o montante em falta. Após remover o crédito liquidado pela operação normal da V2, a segunda dívida continuou em 200 €, a conta passou de 500 € a 400 €, com dois movimentos e reconciliação consistente. Verificaram-se também seleção vazia e créditos novos.

O gráfico foi testado com toque e mudança de página no iPhone. A interface de créditos foi exercitada em PT no iPhone e no iPad Pro de 11 polegadas e em EN no iPad Pro de 13 polegadas. A execução simultânea no mesmo simulador interferiu no arranque de um processo. As execuções seguintes foram separadas por dispositivo. O teste de reabertura passou a aguardar o fecho de cada seletor antes de interagir com o seguinte.

Na repetição isolada no iPhone 17e passaram os 11 testes de domínio e testCreditPreferencesAfterRelaunch. A reabertura confirmou 75%, janeiro excluído, prioridade à maior dívida e a identidade do crédito desmarcado.

Deslocamento contínuo e nomes de apresentação validados em simuladores iOS 26.5. Passaram os 11 testes de CreditForecastTests e três percursos de interface. No iPhone 17e, testCreditChartContinuousScrolling confirmou que um arrasto curto avançou de dezembro para março, a consulta por toque e a distinção de dois créditos com nome igual na seleção, legenda e cartões. testMonthlyCreditPayoffExample confirmou as setas e os meses excluídos. No iPad Pro de 13 polegadas, testPadCreditForecastPT confirmou a descrição Visa Revolut no pagamento e na explicação mensal.

### Nome e descrição na simulação de créditos

O nome original e a descrição livre passam a aparecer juntos em todas as referências da simulação. O teste de interface usa dois créditos com o mesmo nome, um com descrição longa e o outro sem descrição. O gráfico e a seleção foram verificados no iPhone. A verificação visual do estado anual detetou que a primeira versão expunha o estado na acessibilidade sem o desenhar corretamente. O ícone e o texto passaram a ser componentes separados. A nova captura do iPhone confirmou «Liquidado» em verde acima de cada nome. Sem alteração dos saldos, identificadores ou preferências.

### 2026-12-19 — Conta corrente, amortização e transferências

- Os filtros de estado aplicam-se por tipo antes da paginação. Validaram-se as nove combinações e a coexistência de pagamentos e receitas por receber.
- A pré-visualização de amortização mostra a dívida atual, o valor a aplicar e o saldo previsto, sem lançar movimentos. Testes avulso (42 − 12 = 30) e recorrente (125 − 25 = 100).
- Contas e Poupanças partilham a transferência interna V2, incluindo entre poupanças. Os dois efeitos são atómicos e não se editam ou removem isoladamente. O resumo das poupanças inclui entradas e saídas e o histórico contabiliza a transferência uma vez.
- Xcode, iOS 26.5, dados fictícios. Passaram 28 testes em quatro suites, incluindo repetição, restauro e reconciliação, e sete testes distintos de interface em execuções seletivas (seis no iPhone 17e em EN e um no iPad Pro 11 em PT). Sem validação em equipamento físico.

### 2026-12-20 — Subscrições em Insights

Seletor abaixo do título e total. A lista omite a data de início e inclui o mês nas anuais. Dois testes de interface PT e EN passaram no simulador iPhone 17e. Captura PT verificada com título numa linha e ambas as periodicidades em Todos.

### 2026-12-20 — Reforço de poupanças

O cartão usa a simulação de recorrências existente, arredonda cada reforço a cêntimos com Decimal e usa a mesma série para o total, gráfico, objetivo e detalhe mensal. Sem alteração de schema. Xcode no iPhone 17e simulado, com dados fictícios, 11 testes de DatabaseV2AreaRepositoryTests e três testes de interface passaram. Capturas PT e EN verificadas. Com saldo 100, objetivo 900 e remanescente 800, a meta passa de abril a 25% para março a 50% excluindo janeiro. O relançamento preservou a seleção e o reforço anual de 4400. Sem validação específica no iPad ou equipamento físico nesta alteração.

### 2026-12-20 — Revisão transversal da aplicação

Na branch refactor/incremental-performance, a bateria de testes unitários de MoneyControl passou. O Xcode reportou 119 testes em 20 suites, com DatabaseV2PerformanceBenchmarks desativada. Seleção de testes de interface em iOS 26.5 com dados fictícios, sem recorrer a stores pessoais. No iPad Pro 11 passaram os cinco cenários de barra lateral, calendário, criação de planeamento, transferência e simulação de crédito. No iPhone 17e passaram inicialmente sete de nove, incluindo configuração inicial, tutoriais, recorrência anual, subscrições, navegação, pagamentos e histórico. A captura da receita restaurada mostrou dois filtros ativos e o atalho Filtros com distintivo. A largura de acessibilidade do botão passou de 58 para 60 pontos com o distintivo.

Resultados adicionais com bases em memória e testes temporários de diagnóstico, sem alterações ao produto nesta revisão.

- Transferir 40 EUR de uma conta com 100 EUR para poupanças deixou o fecho mensal persistido em 100 EUR. Uma reconstrução de MonthlyCashFlowServiceV2 atualizou o fecho para 60 EUR, em linha com o saldo da conta. Rever TransferServiceV2 para atualizar o fluxo líquido bancário na mesma operação, sem classificar como despesa ou receita.
- Transferir os 100 EUR de uma poupança e eliminar a origem vazia reduziu o histórico geral de uma linha para zero. Reproduzido com destino conta e com destino poupança. O saldo de destino manteve os 100 EUR. Rever a retenção dos efeitos em deleteSavingAccount e a seleção em MovementHistoryV2Repository.
- AnalyticsV2ViewModel somou 100 EUR e 50 USD como 150 USD. Com 100 EUR ativos e 50 EUR numa poupança fechada, o total foi 150 EUR e a lista de poupanças ativas apresenta apenas a primeira. Clarificar o âmbito dos totais e separar moedas.
- Revisão estática das traduções principais, de crédito e de poupanças encontrou as mesmas chaves e formatos em PT e EN. SettingsEditor mantém textos fixos em português nas notificações, bloqueio e palavras-passe de backup. A lista Todos em Subscrições soma valores com periodicidades diferentes sem indicar um período comum. O detalhe do orçamento em SettingsEditor só agrega semiannual, embora a geração também reconheça semi-annually.

Os dois testes inicialmente afetados no iPhone passaram ao repetir com os filtros de estado em Todos. Os dados financeiros estão isolados, mas estes testes herdam preferências do simulador. As alterações temporárias de diagnóstico foram retiradas. Não foi corrida a totalidade dos testes de interface nem realizada validação em equipamento físico.

### Correções após a revisão transversal — 20 de dezembro de 2026

Os testes de regressão reproduziram as sete situações antes de aplicar as correções. Nos testes financeiros, 100 EUR menos uma transferência de 40 EUR para poupanças deixava um fecho de 100 EUR, a eliminação da poupança de origem apagava a linha do histórico, os totais misturavam moedas ou poupanças encerradas e a grafia semi-annually era ignorada no detalhe do orçamento. Na interface, o cartão de Subscrições somava preços por cobrança e as preferências em EN tinham notificações em PT.

O serviço de transferências aplica o fluxo bancário na mesma unidade de trabalho e mantém o controlo de repetição. O marcador monthly-cash-flow-v2 provoca uma reconstrução única dos fechos na próxima atualização das bases antigas. Não há migração de schema. A consulta do histórico recupera a transferência pelo evento de auditoria quando a origem foi eliminada, com paginação própria. O teste cobre também exportação e restauro em memória. Sem evento de auditoria original não se inventa uma transferência histórica.

Os testes de cálculo incluem uma devolução de 12 EUR repetida com o mesmo identificador, fecho de 72 EUR, separação EUR/USD, poupança encerrada e duas despesas semestrais de 25 EUR com total conjunto de 50 EUR em cada semestre. O exemplo de uma mensalidade e uma anuidade de 12,50 cada resulta em 162,50 por ano e 13,54 de média mensal. O teste semanal inclui o ano de 2026 com 53 quintas-feiras.

Validação com Xcode, iOS 26.5 e dados de teste isolados. A última execução unitária em cada formato reportou 126 testes em 21 suites sem falhas e o grupo opcional de benchmarks desativado. Foram exercitados 62 cenários funcionais distintos nos simuladores iPhone 17e, 17 e 17 Pro e 15 cenários nos simuladores iPad Pro 11 e iPad Air 13, com sobreposição entre formatos. As contagens referem-se a execuções seletivas ao longo da revisão. Os fluxos de moeda, subscrições, segurança e backup foram repetidos em ambos os formatos depois dos últimos ajustes.

A primeira execução da validação de subscrições no iPad procurou o título do iPhone. Após usar Summaries na barra lateral, a verificação passou nos dois iPads. Os testes de interface iniciam com filtros de estado neutros para não herdarem os filtros do cenário anterior. As capturas revelaram ainda dois títulos em PT na visão geral EN e o sinal negativo de uma dívida a zero. Os novos testes verificam estes casos. O teste de desempenho de arranque e quatro configurações de lançamento passaram no iPhone 17 Pro. Sem benchmarks com históricos sintéticos de 1 000 a 500 000 movimentos e sem ensaio em equipamento físico ou com dados pessoais.
