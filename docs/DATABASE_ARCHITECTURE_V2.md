# SpendWise — Arquitetura de persistência V2

Estado: proposta baseada na implementação observada em 2026-12-05. Esta tarefa é documental; nenhum modelo ou fluxo funcional foi alterado.

## 1. Diagnóstico da arquitetura atual

### Persistência e container

- `MoneyControl/Item.swift` declara 16 modelos SwiftData: `MoneyTransaction`, `RecurrenceExclusion`, `ExpensePayment`, `PaymentHistoryEntry`, `SpendAccount`, `AccountMovement`, `AuditLogEntry`, `CreditAccount`, `CreditMovement`, `SavingAccount`, `SavingMovement`, `Planning`, `PlanningItemType`, `PlanningItem` e `PlanningMovement`.
- `MoneyControl/MoneyControlApp.swift` expõe apenas `SpendWiseSchemaV1`; o `SpendWiseMigrationPlan` existe, mas tem `stages` vazio. Não existe ainda uma V2 nem uma migração de dados.
- O armazenamento é local (`isStoredInMemoryOnly: false`) e explicitamente sem CloudKit (`cloudKitDatabase: .none`). O ficheiro de entitlements não demonstra sincronização CloudKit.
- A app tem deployment target iOS 26.0; os targets de testes estão em iOS 26.5. O código usa APIs condicionais de iOS 26.

### Modelo e relações atuais

As relações são maioritariamente referências por `UUID`, não `@Relationship` SwiftData. Isso reduz a semântica de cascata, integridade e navegação do grafo, deixando a consistência a cargo das views e serviços.

| Entidade atual | Papel observado | Dependências principais |
| --- | --- | --- |
| `MoneyTransaction` | Movimento avulso e configuração de recorrência na mesma entidade | `accountID`, créditos, poupanças, orçamento |
| `RecurrenceExclusion` | Exceção por transação/mês/dia de ocorrência | `transactionID` |
| `ExpensePayment` | Soma de pagamentos previstos por mês e, opcionalmente, ocorrência semanal | `transactionID`, `monthStart` |
| `PaymentHistoryEntry` | Histórico de pagamento efetivo | `transactionID`, conta |
| `SpendAccount` | Conta e saldo inicial | `AccountMovement` |
| `AccountMovement` | Histórico de entradas, pagamentos, transferências e ajustes | conta, transação, pagamento |
| `AuditLogEntry` | Auditoria com saldo após operação | contas, transação, pagamento, crédito, poupança |
| `CreditAccount`/`CreditMovement` | Créditos e movimentos de crédito | transação e conta através de UUIDs |
| `SavingAccount`/`SavingMovement` | Poupanças e movimentos | transações e contas através de UUIDs |
| `Planning`/`PlanningItemType`/`PlanningItem`/`PlanningMovement` | Planeamentos e movimentos de planeamento | itens, conta e poupança através de UUIDs |

### Consultas e acesso

Foram encontrados 147 usos de `@Query` em 10 ficheiros. Os mais relevantes são:

- `ContentView.swift`: concentra consultas e apresentação da conta corrente/áreas da app.
- `CurrentAccountSummaryViews.swift`: consulta transações, pagamentos, exclusões, contas e movimentos de conta.
- `AccountsViews.swift`, `CreditViews.swift`, `SavingsViews.swift` e `PlanningViews.swift`: carregam coleções inteiras das respetivas áreas e calculam filtros/ordenação em memória.
- `SettingsEditor.swift` e editores: usam consultas largas para backups, edição e ações de recorrência.
- `OnboardingView.swift` e `TransactionEditor.swift`: consultas locais para criação/configuração.

Só foram encontrados 8 `FetchDescriptor`, concentrados em `MoneyCalculationService.swift` e `PerformanceTestData.swift`. O `MoneyCalculationWorker` faz fetch global de `MoneyTransaction`, `ExpensePayment` e `RecurrenceExclusion`; portanto, embora execute fora do corpo da view, ainda tem custo proporcional ao histórico.

### Criação, atualização e eliminação

As mutações estão distribuídas por `ContentView`, `OnboardingView`, `AccountsViews`, `SavingsViews`, `TransactionEditor`, `SettingsEditor`, `CreditViews`, `PlanningViews` e `PerformanceTestData`. Há inserções diretas de `ExpensePayment`, `PaymentHistoryEntry`, `AccountMovement`, `CreditMovement` e `SavingMovement` em múltiplas views. Este é o principal risco de dupla contabilização e de saldos divergentes.

`AccountsViews` calcula o saldo com `SpendAccount.balance(with: movements)`, isto é, a partir de movimentos carregados. A V2 deve persistir o saldo atual e conservar `AccountMovement` para reconciliação.

### Regras financeiras observadas

As regras estão principalmente em `MoneyDomain.swift` e `MoneyCalculationService.swift`:

- tipos de movimento: rendimento e despesa;
- recorrências semanal, mensal, trimestral, semestral, anual e anual por mês configurado;
- datas que usam o último dia do mês quando o dia configurado não existe;
- início, fim e desativação a partir de um mês;
- exclusões por mês e, para semanais, por dia de ocorrência;
- pagamentos parciais e pagamentos semanais alocados por ocorrência;
- pagamentos limitados ao valor previsto;
- rendimentos com orçamento no mês atual, mês seguinte ou mês personalizado;
- resumos mensais, saldo disponível até uma data e regra 50/30/20;
- rendimentos recorrentes recebidos na conta sem recriar ocorrências já consideradas no saldo de abertura.

Os testes existentes cobrem fevereiro/ano bissexto, anual, semanal, exclusões, pagamentos parciais, rendimentos do mês seguinte e ordenação visual. Não há ainda testes de materialização persistida, migração V1→V2 ou reconciliação.

### Backups e sincronização

`SettingsEditor.swift` implementa backup manual JSON, com opção encriptada via CryptoKit, validação de integridade e importação que substitui os dados locais após confirmação. O backup inclui entidades de transações, pagamentos, histórico, exclusões, créditos, poupanças, contas, movimentos de conta, auditoria e planeamentos. Não há sincronização remota ativa. A migração deve preservar este formato ou introduzir um formato versionado compatível.

## 2. Arquitetura V2 recomendada

O princípio é: **calcular quando se altera informação; consultar quando se apresenta informação**.

### Entidades centrais

```mermaid
erDiagram
    MonthlyPeriod ||--o{ MonthlyTransaction : contains
    MonthlyPeriod ||--|| MonthlySummary : summarizes
    RecurringTransaction ||--o{ MonthlyTransaction : materializes
    SpendAccount ||--o{ MonthlyTransaction : affects
    SpendAccount ||--o{ AccountMovement : records
    MonthlyTransaction ||--o{ PaymentHistoryEntry : paid_by
    MonthlyTransaction ||--o{ AccountMovement : reconciled_by
    CreditAccount ||--o{ CreditMovement : contains
    SavingAccount ||--o{ SavingMovement : contains
    Planning ||--o{ PlanningItem : contains
    PlanningItem ||--o{ PlanningMovement : contains
```

### `MonthlyPeriod`

Campos: `id: UUID`, `year: Int`, `month: Int`, `periodKey: Int` ou `String` canónico `YYYYMM`, `state`, `createdAt`, `updatedAt`. Recomenda-se `periodKey` inteiro para ordenação e igualdade, com constraint lógica única `(year, month)` e índice em `periodKey`. O período não deve ser decomposto em tabelas de ano/mês: o domínio de consulta é mensal e essa decomposição acrescentaria relações sem benefício funcional.

### `RecurringTransaction`

Configuração apenas: `id`, título/descrição, valor em unidade monetária segura, tipo, categoria, conta opcional, data de início, data de fim opcional, periodicidade, mês anual quando aplicável, dia/weekday, estado, `disabledFromPeriodKey`, allocation de orçamento, referências a crédito/poupança/planeamento e metadados de ícone. Não representa linhas exibidas da conta corrente.

### `MonthlyTransaction`

Ocorrência concreta: `id`, `periodID`, `periodKey`, `recurringTransactionID?`, `occurrenceKey` estável, `scheduledDate`, `effectiveDay`, `description`, `scheduledAmount`, `paidOrReceivedAmount`, `kind`, `status`, categoria, conta, `budgetPeriodKey?`, referências de domínio, `isIndividuallyModified`, `isExcluded`, `isCancelled`, `createdAt`, `updatedAt`.

`occurrenceKey` deve ser determinístico a partir de uma identidade de recorrência estável, período e ocorrência (por exemplo, dia/weekday), e não do valor ou título. Para movimentos avulsos, usar um namespace de ocorrência avulsa. A unicidade lógica é `(recurringTransactionID, occurrenceKey)`; se CloudKit vier a ser ativado, não depender de `@Attribute(.unique)` sem validar a limitação documentada de CloudKit.

O período orçamental de um rendimento é persistido separadamente de `scheduledDate`, preservando `nextMonth` e o mês personalizado.

### `MonthlySummary`

Campos: `id`, `periodID`, `periodKey`, `openingBalance`, `projectedIncome`, `receivedIncome`, `projectedExpenses`, `paidExpenses`, `unpaidExpenses`, `needsTotal`, `wantsTotal`, `savingsAndDebtTotal`, `projectedClosingBalance`, `actualClosingBalance`, indicadores dos cartões, `calculationVersion`, `lastUpdatedAt`, `isDirty`.

Os campos projetados e reais são distintos. O resumo é atualizado pelo serviço de cálculo quando uma transação, pagamento, conta, recorrência ou domínio relacionado altera o período; a view apenas lê um período e, quando necessário, um pequeno subconjunto filtrado.

### Contas e restantes entidades

`SpendAccount` mantém `initialBalance` e acrescenta `currentBalance`, `balanceUpdatedAt` e, opcionalmente, `balanceVersion`. `AccountMovement` continua a ser o livro de reconciliação, com uma chave de idempotência/operação lógica para transferências e pagamentos.

Créditos, poupanças e planeamentos mantêm os modelos atuais durante a transição. Os movimentos concretos devem referenciar `MonthlyTransaction` por identificador estável, sem criar um segundo efeito na conta quando já existe um movimento de conta associado. Relações SwiftData explícitas podem ser introduzidas gradualmente, mas a migração deve preservar os UUIDs atuais.

## 3. Índices, integridade e dinheiro

Índices propostos: `MonthlyPeriod.periodKey`; `MonthlyTransaction.(periodKey, scheduledDate)`, `periodID`, `recurringTransactionID`, `accountID`, `status`; pagamentos por `(transactionID, periodKey, occurrenceDay)`; movimentos de conta por `(accountID, date)` e chaves de operação; resumo por `periodKey`.

Usar uma representação monetária definida antes da implementação: preferencialmente `Int64` em unidades mínimas da moeda com moeda explícita por store, ou `Decimal` se a compatibilidade do modelo e dos cálculos for validada. A conversão deve ser centralizada; não misturar `Double` persistido com arredondamentos dispersos.

Regras: período único, ocorrência única, referências válidas, pagamento não negativo e limitado ao previsto, débito/crédito com sinal explícito, uma operação de transferência com duas pernas, e `currentBalance` igual ao saldo inicial mais efeitos líquidos do livro. A validação deve ser executável sem depender de views.

## 4. Serviços e consultas

Camadas recomendadas:

- Models: modelos SwiftData versionados e DTOs `Sendable`.
- Repositories: `MonthlyTransactionRepository`, `MonthlySummaryRepository`, `AccountRepository` e repositórios de domínios.
- Domain services: `RecurrenceGenerationService`, `PaymentService`, `BalanceService` e `DatabaseMigrationService`.
- Calculation services: `MonthlySummaryService` e cálculo de reconciliação.
- ViewModels: estado observável limitado ao período/área.
- Views: apenas apresentação e comandos.
- Integrity: `DataIntegrityService` para diagnóstico/reconstrução.

A conta corrente consulta: transações do `periodKey` selecionado, resumo desse período e contas relevantes. Os filtros de conta/categoria/estado devem ser predicates no `FetchDescriptor`; históricos de auditoria, créditos, poupanças e planeamentos não entram nessa consulta. Históricos devem ser paginados.

As operações de escrita passam por um ponto de controlo transacional lógico (`PaymentService`/`BalanceService`), que atualiza ocorrência, pagamento, histórico, movimento de conta, saldo e resumos afetados e só depois faz `save()`. SwiftData não é apresentado como uma transação multi-contexto; a unidade deve viver no mesmo `ModelContext` isolado.

Operações pesadas usam um `ModelActor`/contexto dedicado e DTOs `Sendable`; não transportar instâncias SwiftData entre actors. A UI recebe resultados pequenos e específicos.

## 5. Recorrências materializadas

`RecurrenceGenerationService` garante, de forma idempotente, o período atual e os 12 períodos seguintes. O limite é calculado sempre a partir do calendário atual, não de uma data fixa. Para cada recorrência elegível, cria as ocorrências ausentes, respeitando datas efetivas, dias inexistentes, fim, desativação, exclusões e cancelamentos.

O serviço é chamado na abertura, regresso a `.active` quando necessário, mudança de mês, criação/edição/desativação de recorrência, importação/recuperação e eventual sincronização. Um marcador de última janela tentada pode otimizar o caso normal, mas a unicidade da ocorrência é a proteção principal. O serviço não cria `PaymentHistoryEntry`, `AccountMovement` nem pagamentos: apenas ocorrência projetada.

Alterações de recorrência usam uma política explícita: esta ocorrência cria uma alteração individual; esta e seguintes fecha/versiona a configuração anterior e cria uma nova configuração a partir do período; seguintes aplica a nova configuração apenas a partir do período indicado. Ocorrências históricas pagas não são reescritas. Cancelamentos/exclusões são tombstones persistidos.

## 6. Reconciliação, migração e compatibilidade

`DataIntegrityService` deve validar IDs, duplicados, referências, somas por conta, pagamentos acima do previsto e resumos. Deve oferecer reconstrução de saldo, reconstrução de resumos e correção de projeções retroativas como operações de manutenção, com relatório e backup prévio.

A V2 deve acrescentar `SpendWiseSchemaV2` e stages explícitos no `SchemaMigrationPlan`. A migração recomendada é expandir primeiro, copiar dados e só remover o legado depois da equivalência validada. O backup deve ter `formatVersion`, incluir as novas entidades e aceitar versões anteriores através de adaptadores.

O container atual não usa CloudKit. Se sincronização for futuramente ativada, devem ser validados índices, constraints, relações opcionais e resolução de conflitos; a documentação Apple indica que CloudKit não suporta constraints únicas nem relações não opcionais da mesma forma que o store local. A V2 não deve introduzir dependência de CloudKit nesta fase.

Referências Apple consultadas: [SchemaMigrationPlan](https://developer.apple.com/documentation/swiftdata/schemamigrationplan), [Index](https://developer.apple.com/documentation/swiftdata/index(_:)-74ia2), [ModelContainer](https://developer.apple.com/documentation/swiftdata/modelcontainer), [Concurrency support](https://developer.apple.com/documentation/swiftdata/concurrencysupport) e [CloudKit-compatible schema](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-person-s-devices#Define-a-CloudKit-compatible-schema).

## 7. Decisões pendentes antes de código

1. Confirmar se a moeda mínima é sempre a unidade monetária local e escolher `Int64` ou `Decimal`.
2. Confirmar se CloudKit continua fora do âmbito da V2.
3. Definir o formato exato de `occurrenceKey` e a política de edição de “esta e seguintes”.
4. Confirmar se movimentos de crédito/poupança/planeamento que afetam uma conta devem ser sempre materializados como `AccountMovement`.
