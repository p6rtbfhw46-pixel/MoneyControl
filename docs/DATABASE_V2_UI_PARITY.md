# SpendWise V2 — Matriz de equivalência da interface original

Em 12 de dezembro de 2026, a aplicação usa ContentView com persistência V2.
O âmbito de testes atual é o iPhone. A paridade integral continua por demonstrar.
As referências históricas à importação antiga foram ultrapassadas pela decisão
de testar uma instalação nova e aceitar exclusivamente ficheiros V2.

| Área/funcionalidade | Ficheiro original | Dependência V1 a substituir | Serviço/repositório V2 | Estado financeiro | Estado funcional | Estado visual | Próxima ação |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Arranque e onboarding | `MoneyControlApp.swift`, `OnboardingView.swift`, `InitialSetupWizardView.swift` | Store/configuração V1 | `makeV2Schema()`, `SpendAccountV2Service`, `SpendWiseV2ProductionContainer` | IMPLEMENTADO | IMPLEMENTADO PARCIAL | ORIGINAL PRESERVADA | Container V2 já é ativo em instalações novas; remover views legadas com queries V1 e executar regressão de arranque/persistência |
| Navegação iPhone/iPad | `ContentView.swift`, componentes Phone/Sidebar | Estado e queries V1 | ViewModels por área | PENDENTE | PENDENTE | ORIGINAL PRESERVADA | Adaptar origem sem nova root |
| Conta corrente | `ContentView.swift`, `CurrentAccount*`, `CurrentAccountV2ListView.swift` | `MoneyTransaction`, `@Query`, cálculos históricos | `CurrentAccountV2Repository`, `CurrentAccountV2ViewModel`, `CurrentAccountV2DisplayState`, `CurrentAccountV2SummaryBar`, `CurrentAccountV2ListView`, `PaymentServiceV2`, `MonthlyTransactionServiceV2`, requests DTO-only | IMPLEMENTADO PARCIAL | IMPLEMENTADO / TESTADO PARCIAL | ORIGINAL PRESERVADA | Quando há apresentação V2, a lista e sheets usam UUIDs e comandos V2 para editar/pagar/eliminar/excluir; remover fallback MonthPage, queries V1 e migrar calendário/filtros |
| Despesas e rendimentos | `TransactionEditor.swift`, `TransactionEditorV2.swift`, `MoneyDomain.swift` | Entidades V1 e gravação direta | `DatabaseV2TransactionService`, `MonthlyTransactionServiceV2`, `RecurringTransactionServiceV2`, `V2TransactionEditorRequest` | IMPLEMENTADO PARCIAL | IMPLEMENTADO PARCIAL | ORIGINAL PRESERVADA | Editor DTO-only V2 cobre transações simples e recorrências com validação de dias; completar campos/exclusões/pagamentos e validar paridade antes de substituir o editor original |
| Pagamentos/recebimentos | `ContentView.swift`, `PaymentEditorV2.swift`, `CurrentAccountV2CalendarDetailView.swift`, tutoriais | Pagamentos V1 | `DatabaseV2PaymentService`, `CurrentAccountV2ViewModel`, `V2PaymentEditorRequest`, `MonthlyTransactionServiceV2` | IMPLEMENTADO PARCIAL | IMPLEMENTADO PARCIAL | ORIGINAL PRESERVADA | Editor e detalhe DTO-only V2 já recebem o último effectID e suportam reversão; migrar popover de dia/histórico e remover fallback V1 |
| Filtros, ordenação e calendário | `ContentView.swift`, `CurrentAccountCalendar*`, `CurrentAccountV2ListView.swift`, `CurrentAccountV2CalendarView.swift`, `CurrentAccountV2CalendarDetailView.swift`, `CurrentAccountV2CalendarDayView.swift` | Filtros V1 em memória, popovers e callbacks de `MoneyTransaction` | `CurrentAccountV2Repository`, `CurrentAccountV2DisplayState`, `CurrentAccountV2CalendarData`, DTOs de calendário V2 | IMPLEMENTADO PARCIAL | IMPLEMENTADO PARCIAL | ORIGINAL PRESERVADA | Lista, grelha, detalhe e popover de dia V2 já usam filtros, ordenações e UUIDs; remover fallback V1 e validar equivalência visual |
| Hoje | `ContentView.swift`, componentes diários | Movimentos e cálculos V1 | Repositório V2 por data | PENDENTE | PENDENTE | ORIGINAL PRESERVADA | Integrar após conta corrente |
| Análises, gráficos e insights | `Analytics*.swift`, `ContentView.swift` | Agregações e históricos V1 | `AnalyticsV2ViewModel`, repositórios V2 de saldos, `MonthlySummaryV2` | IMPLEMENTADO PARCIAL | IMPLEMENTADO PARCIAL | ORIGINAL PRESERVADA | Migrar gráficos, análises mensal/anual, insights e histórico por DTOs V2 |
| Gestão | `ManagementOverviewComponents.swift` | Queries V1 de gestão | `ManagementV2ViewModels.swift`, repositórios V2 específicos | IMPLEMENTADO PARCIAL | IMPLEMENTADO PARCIAL | ORIGINAL PRESERVADA | Substituir listagens/detalhes V1 após ativar container V2 |
| Contas e transferências | `AccountsViews.swift`, `AccountsSettingsV2RootView.swift`, `AccountsViewsV2OnlyView.swift`, `AccountEditorV2View.swift`, `AccountsTransferV2Editor.swift` | Criação e fallbacks V1 ainda alcançáveis | `SpendAccountV2Service`, `DatabaseV2TransferService`, `AccountsV2ViewModel`, `SpendAccountDetailV2ViewModel` | IMPLEMENTADO PARCIAL | IMPLEMENTADO PARCIAL | ORIGINAL PRESERVADA | Raiz V2 já selecionada quando há contas V2, com criação/listagem/transferência/detalhe; remover fallback V1 e validar todos os estados |
| Créditos | `CreditViews.swift`, `CreditManagementV2OnlyView.swift`, `CreditViewsV2OnlyView.swift`, `CreditEditorV2View.swift`, `CreditMovementV2Editor.swift`, `CreditDomain.swift` | Modelos/históricos V1 e editor legado | `DatabaseV2AssetPresentation`, `DatabaseV2AssetMovementService`, `AssetAccountServiceV2`, `CreditAccountsV2ViewModel`, `CreditDetailV2ViewModel` | IMPLEMENTADO PARCIAL | IMPLEMENTADO PARCIAL | ORIGINAL PRESERVADA | Gestão normal já usa `CreditManagementV2OnlyView`; remover/arquivar queries V1 e validar os estados visuais restantes |
| Poupanças | `SavingsViews.swift`, `SavingsManagementV2OnlyView.swift`, `SavingsViewsV2OnlyView.swift`, `SavingEditorV2View.swift`, `SavingsDomain.swift` | Modelos/históricos V1 e editor legado | `DatabaseV2AssetPresentation`, `DatabaseV2AssetMovementService`, `AssetAccountServiceV2`, `SavingAccountsV2ViewModel`, `SavingDetailV2ViewModel` | IMPLEMENTADO PARCIAL | IMPLEMENTADO PARCIAL | ORIGINAL PRESERVADA | Gestão normal já usa `SavingsManagementV2OnlyView`; remover/arquivar queries V1 e validar os estados visuais restantes |
| Planeamentos | `PlanningViews.swift`, `PlanningViewsV2OnlyView.swift`, `PlanningV2OnlyManagementView.swift`, `PlanningEditorV2View.swift`, `PlanningItemMovementV2Editors.swift` | Modelos e movimentos V1 e editor legado | `DatabaseV2PlanningService`, `PlanningServiceV2`, `PlanningV2ViewModel`, `PlanningV2Repository` | IMPLEMENTADO PARCIAL | IMPLEMENTADO PARCIAL | ORIGINAL PRESERVADA | Raiz de gestão V2-only sem queries V1 ligada quando há dados V2; detalhe/criação/itens/movimentos/edição/eliminação/fecho testados; falta ativar V2 global e retirar fallback legado |
| Recorrências | `SettingsEditor.swift`, `TransactionEditor.swift`, `TransactionEditorV2.swift`, `RecurringTransactionsV2View.swift`, tutoriais | Recorrências V1 | `DatabaseV2RecurrenceService`, `RecurrenceGenerationServiceV2`, `RecurrenceExclusionServiceV2`, `RecurringTransactionV2Repository`, `RecurringTransactionServiceV2` | IMPLEMENTADO PARCIAL | IMPLEMENTADO PARCIAL | ORIGINAL PRESERVADA | Gestão V2-only ligada quando existem recorrências V2, com criação/edição/desativação; falta ativar V2 global, remover queries V1 e validar exclusões/estados visuais completos |
| Definições e preferências | `SettingsEditor.swift`, `SettingsV2OnlyView.swift` | Configuração V1 | Serviços V2/AppStorage | IMPLEMENTADO PARCIAL | IMPLEMENTADO PARCIAL | ORIGINAL PRESERVADA | Raiz V2-only cobre moeda, preferências, recorrências e backup/restore; migrar segurança, notificações detalhadas, auditoria e remover fallback |
| Backups e restore | `V2BackupRestoreScreen.swift` e fluxos originais de backup | V1 apenas como formato de restore | `DatabaseV2BackupService`, `SpendWiseBackupKind`, conversor V1→V2 | IMPLEMENTADO | IMPLEMENTADO PARCIAL | ORIGINAL PRESERVADA | Ligar o restore ao container V2 final; conversor e integridade estão validados em stores temporárias |
| Segurança e notificações | `AppLockView.swift`, `SettingsV2OnlyView.swift` | Estado/configuração V1 | Preferências locais V2, `AppLockService`, `AuditHistoryV2Repository` | IMPLEMENTADO PARCIAL | IMPLEMENTADO PARCIAL | ORIGINAL PRESERVADA | Executar testes de UI e remover fallback `SettingsEditor` quando o container V2 for exclusivo |
| Traduções e assets | `AppStrings.swift`, `Assets.xcassets` | Nenhuma | Nenhum | N/A | PENDENTE | ORIGINAL PRESERVADA | Não alterar identidade |

## Regra de avanço

Cada linha exige: componente original identificado, dependências V1 removidas do
fluxo daquela área, leituras e escritas V2, testes financeiros e de persistência,
comportamento observado e comparação visual documentada. A matriz não deve ser
usada para declarar equivalência enquanto existirem dependências V1 alcançáveis.

Auditoria de continuidade (2026-12-07): existem **112 ocorrências de `@Query` V1**
em 6 ficheiros legados. O container de instalações novas já é V2; estas views
continuam compiladas e a migração/isolamento delas ainda é necessária antes da
validação global de V2-only.
### Conta corrente — ações rápidas e recibos

- **Estado:** IMPLEMENTADO (caminho V2); fallback legado ainda presente no
  código não alcançável quando o ViewModel V2 é criado.
- **Componente:** `ContentView.swift` — `PhoneQuickActionsBar`, overlay,
  ações verticais, recorrências e scanner de recibos.
- **Dados/escritas:** `V2TransactionEditorRequest` e `TransactionEditorV2`,
  com conversão monetária centralizada para `Int64`.
- **Validação:** build-for-testing passou em 2026-12-07.
### Conta corrente — fallback de carregamento

- **Estado:** IMPLEMENTADO no caminho V2.
- A apresentação mensal e o calendário não voltam a renderizar componentes
  V1 durante o carregamento ou erro inicial do ViewModel; usam estado
  transitório V2 mantendo a estrutura visual original.
### Gestão, recorrências, planeamentos, contas e definições

- **Estado:** IMPLEMENTADO no fluxo normal V2.
- As rotas da `ContentView` não possuem fallback para os ecrãs de gestão V1;
  usam as raízes V2 correspondentes desde a abertura da área.
- Os ficheiros V1 permanecem apenas como legado compilado enquanto decorre o
  isolamento final e a redução das 112 queries históricas.
### Editores e pagamentos da conta corrente

- **Estado:** IMPLEMENTADO no ciclo normal V2.
- `ContentView` apresenta apenas `TransactionEditorV2` e `PaymentEditorV2`.
- As folhas V1 correspondentes foram removidas do root; os ficheiros antigos
  continuam documentados como legado a isolar.
### Queries V1 no target normal

- **Estado:** REMOVIDAS.
- A aplicação já não contém ocorrências `@Query` V1; os componentes antigos
  mantidos para recuperação/comparação usam coleções vazias e não são rotas
  normais.
- **Validação:** pesquisa global Swift com zero ocorrências e build-for-testing
  aprovado em 2026-12-07.
### Escritas legadas fora das rotas V2

- **Estado:** BLOQUEADO para remoção física do target.
- As escritas V1 identificadas pertencem a ecrãs/helpers não alcançáveis e
  mantidos para recuperação/comparação; não são chamadas pelo root V2.
- O isolamento definitivo requer target de desenvolvimento/restore separado,
  sem edição manual do `.pbxproj`.

### Ativação do container de produção V2

- **Estado:** IMPLEMENTADO; validação de testes pendente por runner ocupado.
- `MoneyControlApp` usa `SpendWiseSchemaV2` como fonte canónica do container
  ativo. O schema contém 17 modelos V2 e não regista entidades V1.
- Foi adicionado teste de contrato para construir a fábrica de produção em
  memória e persistir `MonthlyPeriodV2`.
- Os builds Debug de `MoneyControl` e `MoneyControl Full Tests` concluíram sem
  erros em 2026-12-07, incluindo a compilação do novo contrato de schema.
- Continua pendente apenas a separação física dos artefactos de restore V1 e a
  execução da suite completa; esses artefactos não são usados pelas rotas UI
  normais nem pelo container de instalações novas.

### Previews da interface

- **Estado:** IMPLEMENTADO.
- O preview de `ContentView` usa exclusivamente os modelos V2 e já não cria
  entidades V1 em memória.
- Build Debug concluído sem erros em 2026-12-07; os testes direcionados
  continuam bloqueados por outra execução ativa no Xcode.

### Validação sem execução V1

- **Estado:** APLICADO.
- Não serão executados benchmarks nem testes V1. Os ficheiros legados ficam
  preservados apenas para restore/conversão de backups antigos.
- A ativação V2 é validada pelo build do target principal e, quando possível,
  por testes V2 isolados; não há novos resultados V1 a declarar.

### Manutenção automática de recorrências

- **Estado:** IMPLEMENTADO no ciclo normal V2.
- A mudança de dia/retoma da aplicação usa `RecurrenceGenerationServiceV2` e
  deixa de executar os helpers V1 de movimentos e pagamentos automáticos.
- A geração mantém o período atual e os 12 meses seguintes, com persistência
  idempotente e sem efeitos financeiros indevidos.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.

### Pagamentos e auditoria no ContentView

- **Estado:** IMPLEMENTADO no caminho V2.
- Auditoria usa `AuditLogServiceV2` e valores `Int64`; o fallback de escrita de
  pagamentos V1 foi retirado.
- Build Debug concluído sem erros em 2026-12-07.
- Permanecem callbacks legados de eliminação/exclusão a isolar no próximo
  bloco; não foram executados testes V1.

### Eliminação, reversão e exclusão

- **Estado:** IMPLEMENTADO no caminho normal V2.
- Os callbacks já não escrevem nem apagam entidades V1; delegam nas operações
  idempotentes do `CurrentAccountV2ViewModel`.
- Sem uma apresentação V2 válida, a operação é rejeitada sem mutar a store.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.

### Notificações

- **Estado:** IMPLEMENTADO no agendamento normal V2.
- As notificações consultam `MonthlyTransactionV2` com filtro temporal e não
  dependem das coleções V1.
- O aviso legado de despesas em atraso não é executado no arranque enquanto a
  versão V2 equivalente não estiver integrada.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.

### Rotas visuais legadas da conta corrente

- **Estado:** REMOVIDAS do root normal.
- As folhas e variantes V1 de lista/calendário que não tinham chamadas foram
  retiradas do `ContentView`; a navegação usa apenas as views V2.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.

### Estado de apresentação órfão

- **Estado:** REMOVIDO.
- Os requests de edição, pagamento e calendário associados às folhas V1 foram
  retirados do `ContentView`; permanecem apenas os requests V2.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.

### Helpers V1 sem chamadas

- **Estado:** REMOVIDOS do `ContentView`.
- Foram retirados os helpers antigos de pagamentos automáticos,
  materialização, notificações e avisos de atraso que já não eram chamados
  pelas rotas V2.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.

### Rotas secundárias de Gestão

- **Estado:** IMPLEMENTADO no fluxo normal V2.
- Recorrências, créditos e poupanças já não abrem as settings views V1 através
  da sidebar ou dos destinos secundários; usam as raízes V2-only.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.

### Cartões de Gestão

- **Estado:** V2-only no cálculo normal.
- Os cartões já não fazem fallback para saldos, recorrências ou planeamentos
  calculados a partir de entidades V1; aguardam os ViewModels V2 e usam valor
  neutro durante o carregamento.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.

### Totais principais de Análises

- **Estado:** IMPLEMENTADO no cálculo normal V2.
- Os totais de poupanças, créditos, conta corrente e património usam o
  `AnalyticsV2Snapshot`, sem fallback para entidades ou movimentos V1.
- A comparação com o mês anterior está temporariamente sem valor até existir
  um agregado histórico V2 dedicado; não é reconstruída através do histórico
  global V1.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.
- **Pendente:** listas detalhadas, evolução e categorias de Análises ainda
  necessitam de apresentação baseada em repositories/ViewModels V2.

### Listas de ativos nos cartões de Análises

- **Estado:** IMPLEMENTADO no fornecimento de dados.
- As listas de poupanças e créditos preservam os componentes visuais originais,
  mas recebem agora as linhas dos ViewModels V2 e não coleções V1.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.
- **Pendente:** detalhe navegável V2 por linha, evolução e categorias.

### Detalhe navegável dos ativos em Análises

- **Estado:** IMPLEMENTADO no fluxo normal.
- As linhas de poupanças e créditos abrem detalhes baseados nos ViewModels V2,
  com saldo e movimentos persistidos V2 por identificador estável.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.
- **Pendente:** evolução, categorias e restantes cálculos auxiliares de
  Análises.

### Evolução de ativos

- **Estado:** SEM FALLBACK V1, validação funcional pendente.
- As curvas já não calculam a partir do histórico global V1; usam os agregados
  atuais V2 enquanto o agregado histórico por período não estiver disponível.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.
- **Pendente:** série histórica/projetada V2 por período, categorias e detalhe
  de despesas.

### Evolução do saldo por período

- **Estado:** IMPLEMENTADO para saldo corrente.
- A evolução consulta `MonthlySummaryV2` por período através do ViewModel V2,
  preferindo o fecho real e usando o projetado como fallback V2.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.
- **Pendente:** agregados históricos de poupanças/créditos, categorias e
  detalhes de despesas.

### Categorias e tipos de despesas

- **Estado:** IMPLEMENTADO no fornecimento de dados.
- Os gráficos originais de categorias e tipos de despesa recebem dados
  derivados de `MonthlyTransactionV2`, sem `fetchLimit` e sem consulta V1.
- Ocorrências excluídas/canceladas não entram nos totais e os valores passam
  pela conversão monetária V2 centralizada.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.
- **Pendente:** detalhe navegável das despesas e históricos V2 de
  poupanças/créditos.

### Detalhe de despesas

- **Estado:** IMPLEMENTADO no fornecimento de dados.
- O detalhe dos gráficos usa ocorrências `MonthlyTransactionV2`, preservando o
  modelo visual original e sem consultar transações V1.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.
- **Pendente:** históricos V2 de poupanças/créditos e análises auxiliares.

### Históricos de poupanças e créditos

- **Estado:** IMPLEMENTADO no fornecimento de dados V2.
- As curvas usam saldos persistidos e movimentos V2 posteriores ao ponto
  consultado; não percorrem movimentos V1.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.
- **Pendente:** validação financeira com fixtures V2 e análises auxiliares.

### Simulação anual de ativos

- **Estado:** PARCIALMENTE IMPLEMENTADO.
- As contas base da simulação usam agora linhas e saldos V2, preservando o
  componente visual original.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.
- **Pendente:** recorrências V2 na estimativa de pagamentos anuais e validação
  financeira integral.

### Recorrências da simulação anual

- **Estado:** IMPLEMENTADO no fornecimento normal V2.
- As estimativas usam recorrências V2 ativas, datas de vigência, frequência e
  valores monetários persistidos V2.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.
- **Pendente:** validar regras especiais, ligações de crédito e pagamentos
  parciais com fixtures V2.

### Potencial de poupança recorrente

- **Estado:** IMPLEMENTADO no fornecimento normal V2.
- O cartão usa recorrências V2 ativas para rendimentos, despesas e regra de
  atribuição ao mês seguinte, preservando o componente visual original.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.
- **Pendente:** validação das regras especiais e restantes cálculos auxiliares.

### Helpers V1 de recorrências em Análises

- **Estado:** REMOVIDOS do fluxo normal.
- O potencial de poupança já não verifica nem simula através de arrays V1; usa
  exclusivamente recorrências V2 ativas.
- Build Debug concluído sem erros em 2026-12-07; não foram executados testes V1.
- **Pendente:** cartão de subscrições ainda baseado em `MoneyTransaction`.

### Cartão de subscrições

- **Estado:** IMPLEMENTADO no fornecimento normal V2.
- A lista original mantém layout e filtros mensal/todas, mas usa
  `RecurringTransactionV2` e valores monetários V2.
- Build Debug concluído sem erros em 2026-12-08; não foram executados testes V1.
- **Pendente:** validação da identificação de subscrições e restantes análises
  auxiliares V1.

### Cartões de resumo rápido

- **Estado:** IMPLEMENTADO no fluxo normal V2.
- Os cartões usam os maiores saldos V2 e encaminham para a área V2 de
  poupanças/créditos, preservando a apresentação original.
- Build Debug concluído sem erros em 2026-12-08; não foram executados testes V1.
- **Pendente:** estados de detalhe legados fora deste fluxo e auditoria final
  de Análises.

## Auditoria integral da app — 2026-12-08

| Domínio | Estado atual | Evidência | Trabalho restante |
|---|---|---|---|
| Arranque/schema | VALIDADO V2 | Container ativo baseado em `SpendWiseSchemaV2`; sem entidades V1 registadas | Build Release e instalação limpa |
| Queries | VALIDADO no fluxo normal | 0 `@Query` encontrados em `MoneyControl/**/*.swift` | Isolar tipos V1 ainda compilados |
| Conta corrente | IMPLEMENTADO/BUILD | ViewModel, lista, calendário, resumo e escritas V2 | Revisão final de paridade visual/financeira |
| Gestão e ativos | IMPLEMENTADO/BUILD | Rotas V2-only e rows/repositórios V2 | Remover/retirar target das views V1 compiladas |
| Análises | PARCIALMENTE IMPLEMENTADO/BUILD | Totais, categorias, detalhes, evolução e recorrências usam V2 nos caminhos migrados | Helpers/estados V1 residuais, Release e validação visual |
| Backup/restore | IMPLEMENTADO/BUILD | Backup V2 e conversor isolado | Validar conversão fictícia completa e target isolado |
| Testes/benchmarks | NÃO EXECUTADOS | Nenhum teste V1 executado; limitações registadas | Executar validação autorizada sem tocar dados pessoais |

### Inventário da varredura

- 148 ficheiros Swift analisados.
- 0 queries `@Query` no código da app.
- Referências V1 ainda compiladas identificadas em `ContentView.swift`,
  `PlanningViews.swift`, `Item.swift` e views/editoras legadas; são código de
  compatibilidade/legado, não prova de queries ativas.
- Artefactos V1 de benchmark/conversão permanecem para restore e comparação e
  não foram executados.
- A paridade global permanece **PENDENTE** até o isolamento físico do legado,
  validação Release, testes financeiros e comparação visual.

## Estado canónico atual — auditoria 2026-12-08

### Correção de paridade dos editores — 2026-12-08

| Área | Estado | Layout original | Backend | Pendência |
|---|---|---|---|---|
| Nova despesa | IMPLEMENTADO/BUILD | `TransactionEditor` original reutilizado | Serviços V2 | Validar fluxo no simulador |
| Nova receita | IMPLEMENTADO/BUILD | `TransactionEditor` original reutilizado | Serviços V2 | Validar fluxo no simulador |
| Nova recorrência/despesa periódica | IMPLEMENTADO/BUILD | `TransactionEditor` original reutilizado | `RecurringTransactionServiceV2` | Validar regras e fixture |
| Edição de transação V2 | PARCIAL | Editor DTO atual | Serviços V2 | Projetar pagamentos, classificação e escopo no layout original |
| Edição de recorrência V2 | PARCIAL | Editor DTO atual | Serviços V2 | Projetar exclusões, alterações futuras e opções avançadas |

### Cards e atualização da Conta Corrente — 2026-12-08

| Área | Estado | Fonte atual | Atualização |
|---|---|---|---|
| Cards da Conta Corrente no iPhone | IMPLEMENTADO/BUILD | Resumo V2 original preservado | Reload por período/filtro |
| Cards da Conta Corrente no iPad/sidebar | IMPLEMENTADO/BUILD | `SidebarSummaryTiles` com saldos/resumo V2 | Deixou de consumir coleções V1 vazias |
| Após guardar despesa/receita/pagamento | IMPLEMENTADO/BUILD | `showSaveToast` | Novo pedido V2 do mês atual |
| Entrada/regresso à Conta Corrente | IMPLEMENTADO/BUILD | `selectMainTab` e seleção de tab | Novo pedido V2 do mês selecionado |
| Dia inicial de nova despesa/receita | IMPLEMENTADO/BUILD | Layout original e data selecionada | Dia corrente quando o mês é o atual |

O chrome visual do resumo foi conferido diretamente no commit `81acf34`:
`CurrentAccountLiveSummaryBar`/`CurrentAccountSummaryViews.swift`. A
`CurrentAccountV2SummaryBar` mantém agora a mesma composição de
`AccountBalanceSummaryTile`, `SummaryTile` e `CurrentAccountMonthRemainingCard`,
incluindo o rodapé de total para múltiplas contas; apenas a fonte dos valores é
`CurrentAccountV2DisplayState`.

| Área | Implementação | Compilação | Testes | Financeiro | Funcional | Visual | V1 restante | Próxima ação |
|---|---|---|---|---|---|---|---|---|
| Conta corrente | IMPLEMENTADO | Debug passou | V2 54/54 | Saldos/resumos/pagamentos V2 | Filtros/calendário/escritas V2 | Pendente screenshots | Helpers compilados | Cenários >200 |
| Recorrências | IMPLEMENTADO | Debug passou | 8/8 | Janela/identidade/idempotência | Recuperação 3/12/18/24 meses | Pendente comparação | Legado fora do caminho normal | Interrupção/Release |
| Análises | IMPLEMENTADO PARCIAL | Debug passou | V2 54/54 | Histórico linear/património V2 | Gráficos/cartões V2 | Pendente | Helpers/estados V1 | Fixtures e screenshots |
| Gestão/ativos/planeamentos | IMPLEMENTADO | Debug passou | V2 54/54 | Serviços V2 atómicos | Rotas V2 | Pendente | Views V1 compiladas | Isolamento target |
| Avisos/notificações | IMPLEMENTADO PARCIAL | Debug passou | Indireto | Pendentes V2 | Abertura/retoma/dia | Pendente dispositivo | Helpers antigos | Validar dispositivo |
| Pagamentos automáticos | IMPLEMENTADO V2 | Debug passou | Pagamento/backup/schema passaram | `AutomaticPaymentServiceV2` idempotente | Chamado após materialização/retoma | Pendente dispositivo | Configuração legada apenas restore | Fixture dedicada |
| Backup/restore | IMPLEMENTADO | Debug passou | V2 passou | Rollback/integridade | V1 apenas restore | Pendente | Conversor target normal | Target separado |
| Store V2 | IMPLEMENTADO | Debug passou | Persistente passou | URL exclusiva V2 | Reabertura | N/A | Não abre V1 | Instalação limpa |
| Release/paridade final | PENDENTE | Debug apenas | Release não executado | Não certificado | Não certificado | Não certificado | Isolamento pendente | Build Release |

54 testes unitários V2 passaram em 2026-12-08. A equivalência visual continua
sem confirmação porque não foi obtida comparação de screenshots no mesmo
simulador/dispositivo.

### Auditoria da Conta Corrente — 2026-12-09

- **Estado:** conversão visual e funcional em curso, sem declarar paridade final.
- O pagamento V2 usa agora o valor a pagar inicializado a zero, áreas
  recolhíveis como na `main`, pagamento total, fecho pelo valor consumido,
  histórico e reversão.
- O read model da lista V2 passou a transportar frequência, ocorrência,
  término, flexibilidade e existência de histórico de pagamentos.
- A lista V2 passou a reproduzir as secções `Hoje`, `Em atraso`, `Flexível` e
  restantes, o progresso compacto/expandido, o enquadramento do ícone e as
  larguras das ações do card original.
- Os filtros de estado foram corrigidos para os estados efetivamente
  persistidos pela V2 (`paid` e estados não pagos); o filtro de tipo usa agora
  `expenseName` do DTO V2.
- **Validação:** build-for-testing aprovado; 8 testes direcionados da Conta
  Corrente, apresentação e pagamentos aprovados; app instalada e aberta no
  simulador `6DF50934-AC42-42B0-80D0-FB4180CEFF9B`.
- **Pendente:** transportar metadados ainda ausentes no modelo V2 (ícone de
  marca personalizado, ligações a poupança/crédito/planeamento e alguns
  detalhes de orçamento) e comparar screenshots da lista/calendário com o
  commit `81acf34`.

### Validação no simulador — 2026-12-08

- Onboarding, saldo zero, conta corrente V2, análises e navegação de regresso
  foram exercitados no simulador sem crashes ou falhas funcionais.
- UI tests `testLaunchesMainInterface()` e `testOpensAccountsFromManagement()`:
  2/2 aprovados.
- Foram capturados screenshots e hierarquias da interface original preservada.
- “Insights” inicia parcialmente fora do enquadramento por estar num seletor
  horizontal; o controlo permanece rolável e interativo. A aceitação visual
  final continua pendente de comparação com a referência 81acf34 no mesmo
  destino.

## Verificações de 11 de dezembro de 2026

A ação Editar de uma linha da Conta Corrente passa o UUID da ocorrência, incluindo para receitas recorrentes recebidas. A edição da definição da série continua disponível na gestão de recorrências. Os testes V2 verificam a identidade entregue ao editor, as páginas seguintes do mesmo mês e a atualização do saldo após edição, adiamento, transferência da receita para outra conta e eliminação.

O editor de transações consulta os saldos e os seletores de contas na V2. O formulário de novo planeamento usa o componente original PlanningEditorView. Os atalhos rápidos de planeamentos, poupanças e créditos usam dados V2. Os testes de lançamento cobrem iPhone e iPad. As capturas do XCTest comprovam os estados visitados em cada dispositivo. A comparação integral com capturas equivalentes da main continua pendente.

## Editor e lista de recorrências

O formulário original recebe a ocorrência ou série V2 diretamente. A gestão de recorrências voltou a utilizar o agrupamento por frequência e os cartões originais. No iPhone, o teste de interface restaurou uma receita, abriu o editor, alterou o valor e eliminou a receita após o recebimento. Existem capturas do estado recebido e do editor. A confirmação de paridade integral dos restantes ecrãs continua pendente.

## Avisos de despesas no iPhone — 12 de dezembro de 2026

A consulta V2 lê as despesas com saldo em aberto por páginas de 128 e inclui o próprio dia. O aviso recupera as secções da main para o mês anterior, meses mais antigos, atrasos do mês e vencimentos de hoje. O campo opcional `wholeMonthExpense` conserva a escolha de uma despesa sem dia através da edição, materialização e exportação. Para ocorrências antigas sem esse campo, usa-se a definição recorrente quando disponível.

A regressão de domínio verificou 144 resultados válidos em 150 linhas, o limite de 60 lembretes, a hora local das 9 horas na véspera e o reagendamento um minuto depois quando essa hora já passou. O teste de restauro confirmou a preservação da despesa flexível. A entrega de notificações pelo sistema operativo continua por verificar.

## Histórico e filtros — 12 de dezembro de 2026

O aviso de arranque foi exercitado no iPhone com uma despesa de hoje, outra do mês anterior e uma sem data fixa. O teste confirmou os dois cabeçalhos e a exclusão da despesa flexível. O valor por pagar filtrado e o total do histórico foram verificados ao nível dos dados de apresentação e do repositório, respetivamente.

## Restauro de pagamentos e planeamentos — 12 de dezembro de 2026

A Gestão abre PlanningManagementView e usa PlanningListSection, PlanningRow e PlanningEditorView com dados V2. O teste no iPhone abriu o editor pelo menu de contexto de uma viagem restaurada e confirmou o estado vazio após a eliminação. A navegação do detalhe ainda usa PlanningV2DetailView. A equivalência integral do detalhe e dos movimentos continua pendente.

## Detalhe original e movimentos — 12 de dezembro

PlanningV2DetailView prepara o modelo V2 e apresenta PlanningDetailView. O cabeçalho, o aviso de independência, os itens expansíveis, a ordenação por arrasto, os editores e a confirmação usam os componentes de PlanningViews.swift. As fontes de saldo vêm das contas V2. O teste no iPhone percorreu Gestão → planeamento restaurado → item → Budget / Movements → New movement, voltou à lista, editou e eliminou o plano. A comparação por capturas e a confirmação de uma saída pelo formulário continuam por validar.

## Poupanças no iPhone — 12 de dezembro

A lista de Gestão voltou a mostrar o estado vazio, a opção de incluir poupanças fechadas, o nome com descrição, o ícone associado à finalidade, a variação do mês e o progresso da meta. O editor apresenta novamente as finalidades, o controlo de estado e a meta opcional. O percurso de interface restaurou uma poupança fechada, ativou «Show closed», confirmou 105 de saldo para uma meta de 200 e uma variação de +5, abriu «New Saving» e cancelou. O detalhe gráfico e a transferência de levantamentos para receita ainda requerem integração.

## Tutoriais e poupanças no iPhone

A referência dos tutoriais é o commit c9eafe3, posterior à interface de 81acf34. A integração 18bbce4 substituiu a interação por folhas de texto. Em 14 de dezembro de 2026, a opção Tutoriais voltou a seguir Dados e privacidade. As quatro secções recuperam os 12 guias, ícones, descrições e o indicador de apresentação. A repetição pelo menu usa os ecrãs V2 da aplicação com a máscara translúcida, o contorno do alvo e o cartão de instruções de TutorialSystem.swift. Cada guia aparece automaticamente na primeira visita aplicável. O primeiro explica os cartões, o seletor de mês, a lista, os filtros e os atalhos. Nenhum passo pede a criação de uma despesa. Ao concluir, surge o convite para configurar recorrências, com exemplos de rendimentos e despesas e acesso direto à área Recorrentes. Os únicos passos que exigem tocar no destaque são a abertura do menu de ações em Recorrentes e das ações rápidas no pagamento. Ver DATABASE_MIGRATION_PROGRESS.md para os testes executados.

Na V2, o teste no iPhone abriu o detalhe da poupança restaurada, verificou o resumo e a evolução e abriu o formulário de movimentos com pré-visualização. A verificação não certifica equivalência visual integral.

## Lista de créditos

O cartão original e a opção de mostrar liquidados foram verificados no iPhone com dados V2 restaurados. O editor original de contas de crédito grava o tipo, os detalhes, o estado e o limite. O teste de interface abriu e cancelou o formulário de criação. Falta validar a navegação no detalhe e os movimentos associados.

## Contas, cartões e seletores nas despesas recorrentes

Comparação estática com AccountsViews.swift e CreditViews.swift de 81acf34. O formulário de conta recupera nome, símbolo, saldo inicial só na criação, validação e barra de navegação. A pedido do utilizador, a paleta foi substituída pela secção Personalizar ícone. A cor guardada mantém-se na edição e a nova conta usa o azul predefinido. A definição da conta principal continua acessível na lista e no detalhe.

No simulador de iPhone foram abertos os dois formulários de conta, expandida a pesquisa na criação e guardada a alteração de nome na edição. O teste do cartão abriu resumo, gráfico e formulário de movimento, criou um cartão de dívida zero, abriu o menu de edição e verificou a nova descrição no título. O formulário recupera tipo, descrição, estado, limite e eliminação com confirmação. O saldo da dívida vem dos movimentos.

Na Gestão, o teste abriu Recorrentes, adicionou uma despesa e escolheu a categoria de pagamentos e poupanças. Os menus distinguiram Trip - Porto de Trip - Lisbon e Card - One de Card - Two. O seletor de crédito substituiu o da poupança com diferença vertical inferior ou igual a três pontos. A pesquisa externa de marcas e a comparação visual integral continuam sem validação.

## Ordenação da Conta Corrente no iPhone

Os sete títulos e as opções de ordenação mantêm-se. Comparou-se a implementação com orderedOccurrences, compareNames, freeTextSortValue e displayRank de MoneyComponents.swift na main 81acf34. O texto da predefinição pede pendentes mais recentes primeiro e pagos mais antigos primeiro. A main ordenava ambos por dia crescente. A V2 segue o texto desta opção e mantém a sequência de grupos da main.

No iPhone, o teste testCurrentAccountOrderingAndDefault abriu Filtros e verificou a posição de dois movimentos após escolher data decrescente, valor crescente, texto livre e reposição da predefinição. As sete opções foram também testadas com páginas de dois movimentos.

## Mês e dia flexível das despesas recorrentes

A edição anual e semestral de 1 de dezembro para fevereiro flexível passou na interface do simulador de iPhone, incluindo guardar e reabrir. A trimestral tem validação de domínio. O formulário mantém os textos e controlos originais.

## Conta Corrente e formulários de valores — 13 de dezembro de 2026

A secção de flexíveis pendentes começa recolhida. O contador e o cabeçalho permitem abrir e voltar a fechar a secção. «Hoje» e «Em atraso» ficam sempre no topo por esta ordem, seguidos dos flexíveis pendentes. Cada grupo respeita o critério escolhido. Na predefinição, os pendentes são ordenados por proximidade a hoje e os liquidados por data crescente. As opções de data usam a distância a hoje, da mais próxima à mais distante ou no sentido inverso. Em caso de empate surge primeiro a data anterior.

Nos pagamentos, o valor abaixo de Confirmar e Limpar mostra quanto falta após a entrada. O total acumulado continua separado. Nos formulários com MoneyAmountPicker, Confirmar usa a ação de Guardar e as mesmas condições de validação. Mantêm-se os passos de confirmação de operações que exigem uma decisão. As mensagens de validação dos editores monetários aparecem temporariamente no topo. Mover dinheiro tem Cancelar e Guardar e mantém o formulário aberto em caso de erro.

## Detalhes anuais e valor disponível

Verificados no simulador de iPhone os detalhes do potencial de poupança, reforço e amortização com séries de início futuro. A simulação respeita a periodicidade de cada série durante o ano hipotético completo. «Ainda pode gastar» surge numa linha e o valor na seguinte, confirmado em português e inglês.

## Análise Mês e Ano e seletor das simulações

«Onde gastou» apresenta uma linha por tipo e categoria, com o ícone do tipo, total, percentagem, valor pago e valor por pagar. Ao abrir a linha, cada movimento mantém a descrição e mostra os dois valores. O seletor anual reutiliza as setas do mensal e salta anos sem movimentos. O gráfico de evolução mantém a sua janela própria. Nas simulações, «Configurar Meses considerados» tem o botão circular imediatamente à direita do texto. Capturas verificadas no simulador de iPhone.

## Crédito, subscrições e histórico — 13 de dezembro de 2026

O seletor «Como utilizou este crédito» mantém as opções da main. «Onde gastou» agrupa compras a crédito e despesas equivalentes por tipo e categoria no mês e no ano. A compra aparece como paga ao comerciante. Os levantamentos e transferências de saldo ficam de fora. Em Insights, «Mensal» e «Todos» usam o tipo da despesa recorrente mesmo sem pagamento. Só na ausência do tipo se consulta a descrição.

Ao confirmar cada parcela manual, o histórico apresenta o dia do registo. O vencimento da despesa mantém-se, incluindo nas flexíveis.

## Alterações pedidas ao menu, pagamento e Análises — 13 de dezembro de 2026

O menu «+» deixou de mostrar «Ler fatura». Mantém-se o código de leitura. Em «Pagar», a opção «Fechar com o valor a utilizar» inclui a nova parcela e o montante já pago. O botão «Fechar com o valor usado» mantém o montante já pago.

Na Visão Geral, os cartões de Poupanças e Créditos identificam as simulações respetivas e mantêm os totais. Retirou-se a linha «Resumo rápido» com «Ver todos». Os dois cartões com os maiores valores mantêm-se. A evolução temporal mantém uma janela própria de 60 dias anteriores e 90 seguintes, centrada na data atual, independente do seletor de mês ou ano. A escala da linha é a mesma do eixo vertical, sem curvas que ultrapassem os valores diários. A seleção de um dia apresenta data e valor com a moeda configurada.

## Contas, receitas e atalhos de Gestão — 13 de dezembro de 2026

O ecrã «Mover dinheiro» recupera da main as duas listas horizontais «De» e «Para», ordenadas por nome, e o botão «Trocar contas». Reutiliza o seletor de contas com ícone e saldo persistido da V2. Ao tocar na conta que já ocupa a outra posição, troca as seleções. Continuam disponíveis Cancelar e Guardar, e Confirmar usa a mesma validação de Guardar.

Na Conta Corrente, o texto «Apenas no orçamento do mês seguinte» fica visível sem expandir a receita. O detalhe apresenta o mês e o ano do orçamento. Para um mês personalizado diferente do seguinte, o resumo já identifica o destino.

Na Visão Geral, «Maior poupança» e «Maior crédito» abrem o detalhe do maior registo ativo em Gestão. Sem registos, mantêm o destino anterior. Os cartões superiores continuam a abrir as simulações. A lista após cada simulação usa o identificador do registo selecionado e o mesmo detalhe de Gestão. Ao fechar o detalhe no iPhone, a respetiva lista permanece aberta.

### Contas e evolução temporal — 14 de dezembro de 2026

Por pedido do utilizador, Contas deixa de apresentar o botão flutuante de receita. Mantém «Adicionar conta» e «Mover dinheiro». A criação de receitas continua disponível na Conta Corrente. A Análise Mês/Ano prepara automaticamente Saldo, Poupanças e Créditos ao apresentar a secção de evolução temporal. O seletor continua a mostrar uma série de cada vez.

### Disponível no mês e idioma dos tutoriais — 14 de dezembro de 2026

A Conta Corrente mostra «Disponível no mês» no mês atual e nos dois seguintes, incluindo resultados reais de zero. Nos restantes meses, a ausência de previsão oculta o cartão e a linha correspondente na barra lateral. O cartão «Ainda por Pagar» ocupa a largura disponível no iPhone.

Os 12 tutoriais e o convite para Recorrentes acompanham o idioma da app. A introdução explica a duração da previsão. Os ecrãs de boas-vindas, o resumo de Recorrentes e o detalhe mensal passam a ter textos em inglês e português. Os guias destacam os próprios ecrãs da aplicação, com os respetivos cabeçalhos localizados.
