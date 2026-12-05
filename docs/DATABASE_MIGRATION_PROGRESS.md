# SpendWise — Progresso da migração V2

Atualizado em 2026-12-05. Estado: Fase 0 encerrada com baseline parcial documentada; Fase 1 iniciada. Os modelos legados e o container ativo ainda não foram alterados.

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
- [~] Implementar schema V2 (modelos paralelos e preview container criados; ainda não registados no container ativo).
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

Fase 0 está encerrada com limitações documentadas. A baseline de arranque e os testes existentes são válidos; a baseline de massa controlada ficou sem resultados por duração excessiva do runner. O harness foi preservado para comparação futura. A Fase 1 foi iniciada com modelos paralelos V2, preview container isolado em memória, conversão monetária centralizada, repositórios limitados por período, materialização incremental idempotente de recorrências, serviços financeiros transacionais, resumos persistidos, reconciliação de saldos e drafts puros para conversão. A estratégia foi alterada para não levar migração V1 automática para produção: falta criar a ferramenta temporária de conversão de backup, inventariar configurações fora do JSON, validar importação numa instalação V2 limpa e executar a equivalência financeira. Tudo permanece fora do container ativo e nenhum dado pessoal foi alterado. Antes da publicação, será obrigatória a remoção do legado V1 do target de produção.
