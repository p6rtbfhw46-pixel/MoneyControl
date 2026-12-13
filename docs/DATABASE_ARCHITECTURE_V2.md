# SpendWise — Arquitetura de persistência V2

## Estado em 12 de dezembro de 2026

Nesta branch, MoneyControlApp apresenta ContentView sobre SpendWiseSchemaV2. As instalações novas criam diretamente os 18 modelos V2. O restauro aceita apenas o envelope spendwise-v2-backup, incluindo a variante cifrada. A versão 1 do envelope identifica o formato do ficheiro V2. A chave de derivação da cifra mantém o identificador original para permitir a leitura de backups V2 já exportados. Não há conversão da base anterior no arranque ou na importação.

Os onze tipos de apresentação de Item.swift são objetos observáveis transitórios, sem importação de SwiftData ou anotação @Model. Preservam a interface original e não pertencem ao contentor. O relatório DATABASE_VALIDATION_REPORT.md identifica a cobertura das regressões no iPhone.

O símbolo de uma conta é a alternativa local quando não existe uma imagem disponível. SpendAccountV2 persiste o nome da marca, domínio e URL opcionais. A criação e a edição partilham o seletor de marcas das transações. A pesquisa só usa texto introduzido no campo da marca. A troca da conta principal preserva a imagem existente. O restauro V2 também lê ficheiros sem estes campos.

A conta de crédito pode começar com dívida zero. Nesse caso a criação fica na auditoria sem movimento inicial. Os movimentos de crédito têm índices por data e por conta, data e identificador. Os pagamentos de despesas ligadas abatem a dívida ou depositam na poupança através do identificador do efeito de pagamento. Os adiantamentos de crédito com destino a uma conta geram um lançamento identificado na conta e atualizam o fluxo mensal.

## 1. Diagnóstico histórico da arquitetura inicial na main

### Persistência e container

- `MoneyControl/Item.swift` declara exatamente 15 modelos SwiftData persistidos: `MoneyTransaction`, `RecurrenceExclusion`, `ExpensePayment`, `PaymentHistoryEntry`, `SpendAccount`, `AccountMovement`, `AuditLogEntry`, `CreditAccount`, `CreditMovement`, `SavingAccount`, `SavingMovement`, `Planning`, `PlanningItemType`, `PlanningItem` e `PlanningMovement`. `MoneyCalculationWorker` é um `@ModelActor`, não um modelo persistido adicional; a ocorrência textual extra de `@Model` no inventário provém desse atributo.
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

Estado efetivo do preview implementado: o `SpendWiseSchemaV2Preview` regista atualmente 17 modelos SwiftData V2 — os 14 modelos base (`MonthlyPeriodV2`, `RecurringTransactionV2`, `MonthlyTransactionV2`, `MonthlySummaryV2`, `RecurrenceGenerationMarkerV2`, `SpendAccountV2`, `AccountMovementV2`, `CreditAccountV2`, `SavingAccountV2`, `CreditMovementV2`, `SavingMovementV2`, `PlanningV2`, `PlanningItemV2` e `PlanningMovementV2`) mais `PaymentHistoryEntryV2`, `RecurrenceExclusionV2` e `AuditLogEntryV2`. Os três modelos adicionais tornam explícitos os históricos e tombstones que antes estavam apenas parcialmente representados na ocorrência e nos drafts de conversão. A V2 continua isolada e ainda não substitui a arquitetura ativa.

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

`SpendAccount` mantém `initialBalance` e acrescenta `currentBalance`, `balanceUpdatedAt` e `balanceVersion`. `CreditAccount` acrescenta `currentBalance`, `balanceUpdatedAt` e `balanceVersion`; `SavingAccount` acrescenta os mesmos campos. A consulta normal lê estes valores persistidos sem carregar os históricos. `AccountMovement`, `CreditMovement` e `SavingMovement` continuam a ser os livros históricos reconciliáveis.

Créditos, poupanças e planeamentos mantêm os modelos atuais durante a transição. Os movimentos concretos devem referenciar `MonthlyTransaction` por identificador estável, sem criar um segundo efeito na conta quando já existe um movimento de conta associado. Relações SwiftData explícitas podem ser introduzidas gradualmente, mas a migração deve preservar os UUIDs atuais.

## 3. Dinheiro, arredondamento e identidade

Valores monetários persistidos devem usar preferencialmente `Int64` em unidades mínimas da moeda, com a escala (`minorUnitScale`) e o código da moeda definidos explicitamente. Não se assume que todas as moedas têm duas casas decimais. Cálculos intermédios, percentagens e juros usam `Decimal` quando necessário.

Conversões `Double`→`Int64`, `Int64`↔`Decimal`, formatação e arredondamento ficam num componente monetário único. A migração deve aplicar uma política documentada de arredondamento, produzir relatório de valores alterados e permitir comparar soma antes/depois. Não misturar `Double` persistido com arredondamentos dispersos.

A identidade da ocorrência recorrente é composta por uma identidade estável da configuração e um token canónico de ocorrência. A configuração pode ter várias revisões (`revisionID`), mas a identidade lógica da ocorrência não muda: `occurrenceIdentity = recurringIdentity + occurrenceToken`; `occurrenceKey` é a representação persistida dessa identidade. O token representa o período e a posição da ocorrência (dia efetivo ou ocorrência semanal), não o título, valor ou data editável. Assim, alterar individualmente data, descrição ou valor conserva a identidade e não cria uma segunda ocorrência. Ao alterar “esta e seguintes”, a revisão anterior fica fechada/tombstoned para os períodos abrangidos e a nova revisão passa a ser a fonte de configuração; os tokens já materializados mantêm-se. A unicidade é aplicada à identidade da ocorrência, não à revisão nem aos atributos editáveis. Esta regra cobre semanal, mensal, trimestral, semestral e anual, incluindo meses curtos e dias inexistentes.

## 4. Integridade relacional

Índices propostos: `MonthlyPeriod.periodKey`; `MonthlyTransaction.(periodKey, scheduledDate)`, `periodID`, `recurringTransactionID`, `accountID`, `status`; pagamentos por `(transactionID, periodKey, occurrenceDay)`; movimentos de conta por `(accountID, date)` e `operationID`; resumos por `periodKey`; créditos e poupanças por `(accountID, date)`/entidade e `operationID`.

| Relação | Cardinalidade | Obrigatoriedade e regra |
| --- | --- | --- |
| `MonthlyPeriod` → `MonthlyTransaction` | 1:N | `periodID` obrigatório; apagar período é proibido se houver ocorrências |
| `MonthlyPeriod` → `MonthlySummary` | 1:1 | resumo obrigatório para período materializado; `periodKey` único |
| `RecurringTransaction` → `MonthlyTransaction` | 1:N | configuração opcional em movimento avulso; ocorrências recorrentes têm identidade e revisão obrigatórias |
| `SpendAccount` → `AccountMovement` | 1:N | movimento de conta obrigatório para qualquer alteração efetiva do saldo |
| `MonthlyTransaction` → `PaymentHistoryEntry` | 1:N | pagamento deve referenciar ocorrência existente; histórico não é apagado automaticamente |
| `CreditAccount` → `CreditMovement` | 1:N | `creditID` obrigatório; apagar exige encerramento ou migração explícita |
| `SavingAccount` → `SavingMovement` | 1:N | `savingID` obrigatório; apagar exige encerramento ou migração explícita |
| `Planning` → `PlanningItem` → `PlanningMovement` | 1:N:N | itens/movimentos não podem ficar órfãos |

Campos de identidade e período são obrigatórios. Datas de fim, conta associada a um movimento puramente orçamental, `recurringTransactionID` em avulsos, referências de domínio e `budgetPeriodKey` são opcionais conforme o tipo. `periodID` e `periodKey` devem ser escritos juntos e validados contra `MonthlyPeriod`; `budgetPeriodKey` pode diferir do período da ocorrência, mas deve apontar para um período existente. Restrições de unicidade: `periodKey`; `occurrenceIdentity`/`occurrenceKey` por ocorrência; `effectID` por efeito persistido; e, quando aplicável, IDs naturais de domínio. `operationID` não é único: identifica uma operação lógica e pode ser partilhado por vários efeitos, como as duas pernas de uma transferência. Quando necessário, a unicidade do efeito pode ser expressa por `effectID` ou pelo conjunto `(operationID, effectRole, accountID)`. Preferir relações SwiftData explícitas quando permitirem cascata/validação sem tornar a migração ou futura sincronização incompatível.

Referências órfãs são rejeitadas na escrita e detetadas pela reconciliação. Eliminações financeiras usam cancelamento/tombstone; apagar fisicamente só é permitido para dados nunca referenciados ou numa operação de manutenção com backup. Uma operação financeira tem `operationID` idempotente, comum a todos os seus efeitos, mas não necessariamente único entre esses efeitos. Cada efeito tem o seu `effectID`/papel único; deste modo uma transferência pode ter uma perna de débito e uma perna de crédito sem violar a unicidade.

Uma operação que altere saldo cria/atualiza o respetivo `AccountMovement`; transferências criam duas pernas ligadas pelo mesmo `operationID`; pagamentos, créditos, poupanças e planeamentos que tenham efeito numa conta não podem também criar um efeito independente noutra camada. A unidade de persistência usa um único `ModelContext` isolado, valida pré-condições, aplica todos os efeitos e executa um único `save()`. Em falha, descarta o contexto/transação lógica, restaura o snapshot em memória e não publica nenhum saldo/resumo parcial. Recuperação interrompida usa backup, marcador de fase e reconciliação.

## 5. Serviços e consultas

Durante a consolidação, os testes usam o preview schema isolado (`SpendWiseSchemaV2Preview`) e `SpendWiseV2PreviewContainer.makePersistent(at:)`. O container ativo da aplicação usa agora `SpendWiseSchemaV2` através de `SpendWiseV2ProductionContainer`, com localização V2 explícita, `cloudKitDatabase: .none`, sem migração automática e sem abrir a store V1.

### Estado atual da store de produção

O fluxo normal usa `SpendWiseV2ProductionContainer.makePersistent()`, com schema
`SpendWiseSchemaV2` e localização explícita em
`Application Support/SpendWise/V2/SpendWiseV2.sqlite`. Uma store V2 de
desenvolvimento já existente em `Application Support/SpendWise/V2Development`
é reutilizada quando a localização canónica ainda não existe. A store V1 não é
aberta, migrada, apagada ou usada como fallback. O restore de backup continua a
ser o único fluxo autorizado a interpretar V1.

Camadas recomendadas:

- Models: modelos SwiftData versionados e DTOs `Sendable`.
- Repositories: `MonthlyTransactionRepository`, `MonthlySummaryRepository`, `AccountRepository` e repositórios de domínios.
- Domain services: `RecurrenceGenerationService`, `PaymentService`, `BalanceService` e `DatabaseMigrationService`.
- Calculation services: `MonthlySummaryService` e cálculo de reconciliação.
- ViewModels: estado observável limitado ao período/área.
- Views: apenas apresentação e comandos.
- Integrity: `DataIntegrityService` para diagnóstico/reconstrução.

A conta corrente consulta: transações do `periodKey` selecionado, resumo desse período e saldos atuais das contas relevantes. Os filtros de conta/categoria/estado devem ser predicates no `FetchDescriptor`; não carrega histórico integral de transações, pagamentos, movimentos de conta, crédito, poupança ou auditoria, nem calcula assinaturas globais. Históricos devem ser paginados. As análises anuais leem `MonthlySummary` por intervalo de `periodKey`; só fazem consultas detalhadas específicas por período/categoria/entidade quando o cartão exige detalhe.

As operações de escrita passam por um ponto de controlo transacional lógico (`PaymentService`/`BalanceService`), que atualiza ocorrência, pagamento, histórico, movimento de conta, saldo e resumos afetados e só depois faz `save()`. SwiftData não é apresentado como uma transação multi-contexto; a unidade deve viver no mesmo `ModelContext` isolado.

Operações pesadas usam um `ModelActor`/contexto dedicado e DTOs `Sendable`; não transportar instâncias SwiftData entre actors. A UI recebe resultados pequenos e específicos.

## 6. Recorrências materializadas

`RecurrenceGenerationService` garante, de forma idempotente, o período atual e os 12 períodos seguintes. O limite é calculado sempre a partir do calendário atual, não de uma data fixa. Se a app esteve inativa, recupera também todos os períodos em falta desde o último marcador conhecido, mesmo que já tenham passado, sem criar pagamentos, recebimentos ou `AccountMovement`. Para cada recorrência elegível, cria as ocorrências ausentes, respeitando datas efetivas, dias inexistentes, fim, desativação, exclusões e cancelamentos.

O serviço é chamado na abertura, regresso a `.active` quando necessário, mudança de mês, criação/edição/desativação de recorrência, importação/recuperação e eventual sincronização futura. O marcador da última janela garantida só é atualizado depois de todas as ocorrências em falta serem inseridas e o `save()` terminar com sucesso. Em falha ou interrupção, o marcador permanece no valor anterior; uma nova execução consulta as identidades existentes e retoma de forma idempotente, sem duplicados. O serviço não cria `PaymentHistoryEntry`, `AccountMovement` nem pagamentos: apenas ocorrências projetadas. A geração não corre durante a renderização, scroll ou alterações puramente visuais.

Alterações de recorrência usam uma política explícita: esta ocorrência cria uma alteração individual; esta e seguintes fecha/versiona a configuração anterior e cria uma nova configuração a partir do período; seguintes aplica a nova configuração apenas a partir do período indicado. Ocorrências históricas pagas não são reescritas. Cancelamentos/exclusões são tombstones persistidos.

## 7. Reconciliação, migração e compatibilidade

`DataIntegrityService` deve validar IDs, duplicados, referências, somas por conta, pagamentos acima do previsto e resumos. Deve oferecer reconstrução de saldo, reconstrução de resumos e correção de projeções retroativas como operações de manutenção, com relatório e backup prévio.

A V2 será a primeira estrutura de persistência publicada em produção. Uma instalação nova deve criar diretamente `SpendWiseSchemaV2`, sem instanciar `SpendWiseSchemaV1`, sem executar stages V1→V2, sem carregar serviços de cálculo legados e sem verificações de conversão no arranque. A aplicação distribuída deve conter apenas os modelos, serviços e consultas V2 necessários à operação normal, mantendo apenas infraestrutura versionada para futuras migrações entre versões públicas.

Os dados do iPhone pessoal de desenvolvimento serão tratados numa conversão única e externa ao fluxo normal da aplicação. O procedimento recomendado é: exportar um backup V1 completo; preservar o original em modo somente leitura; converter o backup numa ferramenta/target temporário de desenvolvimento usando os drafts de `DatabaseV2MigrationDrafts.swift`; validar contagens, relações, arredondamentos, saldos, resumos e equivalência financeira; importar o backup V2 pelo mecanismo normal de importação; e repetir a reconciliação após a importação. O conversor pode ser arquivado numa branch, tag ou ferramenta independente e não deve permanecer no target de produção.

O backup V1 atualmente documentado é JSON, opcionalmente encriptado, e cobre as entidades persistidas observadas: transações, pagamentos, histórico, exclusões, créditos, poupanças, contas, movimentos, auditoria e planeamentos. AppStorage, UserDefaults, Keychain, ficheiros auxiliares e preferências não persistidas no JSON não podem ser presumidos como incluídos; devem ser inventariados e exportados separadamente quando forem relevantes. A importação deve declarar explicitamente quais configurações foram incluídas, omitidas ou recriadas por valor predefinido.

O relatório da conversão deve incluir versão do formato, checksum do backup de entrada e saída, contagens por entidade, relações órfãs/duplicadas, IDs preservados, diferenças de arredondamento, saldos por conta, créditos, poupanças, totais mensais projetados/reais, pagamentos parciais/totais, recorrências, exclusões e períodos orçamentais. A materialização deve incluir o histórico necessário e a janela do mês atual mais 12 meses, sem criar pagamentos, recebimentos ou movimentos reais fictícios. Em caso de falha, a store/backup original permanece recuperável e a importação V2 é descartada ou restaurada como cópia incompleta, nunca aplicada silenciosamente.

O container atual não usa CloudKit. CloudKit fica fora do âmbito desta implementação. Os IDs estáveis, `operationID`, tombstones, versões e ausência de dependência de APIs CloudKit deixam a arquitetura preparada para futura sincronização; nessa altura terão de ser validados índices, constraints, relações opcionais e resolução de conflitos. A V2 não introduz dependências ou funcionalidades CloudKit.

Referências Apple consultadas: [SchemaMigrationPlan](https://developer.apple.com/documentation/swiftdata/schemamigrationplan), [Index](https://developer.apple.com/documentation/swiftdata/index(_:)-74ia2), [ModelContainer](https://developer.apple.com/documentation/swiftdata/modelcontainer), [Concurrency support](https://developer.apple.com/documentation/swiftdata/concurrencysupport) e [CloudKit-compatible schema](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-person-s-devices#Define-a-CloudKit-compatible-schema).

## 8. Decisões definitivas

1. Persistir dinheiro preferencialmente como `Int64` em unidades mínimas, com escala/moeda explícitas; usar `Decimal` nos cálculos intermédios, percentagens e juros.
2. Manter CloudKit fora desta implementação, sem impedir sincronização futura.
3. Usar identidade determinística, estável e independente de atributos editáveis para ocorrências recorrentes.
4. Materializar sempre o mês atual, os 12 meses seguintes e períodos em falta após inatividade.
5. Centralizar operações financeiras com `operationID`, `AccountMovement` obrigatório para efeitos em conta e uma unidade de persistência claramente definida.
6. Persistir também saldos atuais de `CreditAccount` e `SavingAccount`, mantendo os históricos reconciliáveis.
7. Usar resumos mensais persistidos nas análises anuais e consultas específicas para detalhes.
8. Não incluir uma migração automática V1→V2 na produção: a preservação do dispositivo de desenvolvimento será feita uma única vez por backup convertido, validado e importado.
9. Antes da primeira publicação, remover do target de produção os modelos, serviços, consultas e conversores exclusivos da V1; manter apenas backup/importação, reconciliação e infraestrutura para futuras versões públicas.
### Repositórios por área funcional

O contexto `DatabaseV2RepositoryContext` agrega repositórios independentes para períodos, movimentos mensais, resumos, contas de despesa, crédito, poupança e planeamentos. As consultas de movimentos de crédito, poupança e planeamento recebem o identificador da entidade-pai, ordenam por data/identidade estável e aplicam `fetchLimit`. Esta fronteira impede que uma view de uma área carregue o histórico de outra.

Os repositórios são usados pela camada V2 e não constituem ainda a substituição dos editores V1. A integração das views deve reutilizar o mesmo contexto e os serviços transacionais, mantendo a regra de que alterações financeiras passam por um serviço comum.
### Estado da integração da aplicação nesta branch

Os modelos, schema, serviços, repositórios e testes V2 foram transferidos para
esta branch, mas ainda é necessário confirmar a sua inclusão nos targets Xcode.
`MoneyControlApp.swift` ainda usa o schema V1 e apresenta `ContentView`; as
consultas globais e escritas V1 ainda existem no fluxo original. Portanto, não
há ainda container V2 ativo, paridade funcional ou paridade visual validada.

`SpendWiseV2RootView` não é uma interface aceite para a integração final. A
próxima integração deve preparar um container V2 isolado, adaptar os ecrãs
originais por área e só trocar o arranque para V2 depois de todas as views
alcançáveis deixarem de depender do schema V1.

### Restauro e materialização de receitas

O esquema normal não abre a base antiga. O restauro aceita ficheiros antigos e nativos. Usa a identidade da ocorrência, o mês e, nas séries semanais, o dia. Reconcilia extrato, histórico e montante pago agregado antes de processar as receitas vencidas. Os tipos personalizados de itens de planeamento são entidades PlanningItemTypeV2 ligadas ao planeamento por UUID.

A data de vencimento da receita é comparada ao nível do dia civil. O processamento ocorre na utilização da aplicação, incluindo o arranque, o regresso ao primeiro plano e a mudança de dia. Uma alteração ao valor, à conta ou à data de uma receita recebida reconcilia os movimentos e o estado na mesma gravação.

## Histórico e filtros — 12 de dezembro de 2026

O campo opcional wholeMonthExpense da ocorrência distingue despesas sem dia fixo de despesas do primeiro dia. Se faltar num registo anterior, a apresentação e os lembretes usam a definição recorrente quando disponível. As definições de contas e planeamentos alimentam os totais da Gestão. Os movimentos do histórico são consultados por intervalo semiaberto, com ordenação por data, título e UUID para estabilizar a paginação.

## Restauro de pagamentos e planeamentos — 12 de dezembro de 2026

O restauro recupera entradas de pagamento ausentes a partir do extrato, sem aplicar novamente o débito. As referências de movimentos de planeamento apontam para o identificador efetivo após a reconciliação. A eliminação de um planeamento acumula as reversões dos movimentos da conta, despesas e poupanças no mesmo contexto antes de gravar.

## Pagamentos de contas entretanto eliminadas

PaymentHistoryEntryV2 conserva uma marca opcional postingRetired quando o utilizador elimina uma conta secundária a zero. A referência passa para a conta principal da mesma moeda ou outra elegível. A marca permite distinguir uma parcela cujo movimento foi retirado de propósito de uma parcela cujo movimento está em falta no backup. O valor continua a contar como pago. Ao reverter, a aplicação desfaz o efeito ligado na poupança ou no crédito, sem criar um crédito bancário na conta substituta. Uma entrada sem marca mantém a regra de reconciliação anterior. A marca também segue no backup V2.
