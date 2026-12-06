# SpendWise V2 — Matriz integral de equivalência da interface

Esta branch mantém a aplicação original como base. A V2 deve substituir a persistência e o processamento financeiro sem alterar a aparência, navegação, textos, estados, interações ou funcionalidades.

| Área/funcionalidade | Ficheiro/componente original | Dependência V1 a substituir | Serviço/repositório V2 | Estado financeiro | Estado funcional | Estado visual | Pendente |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Arranque e onboarding | `MoneyControlApp.swift`, `OnboardingView.swift`, `InitialSetupWizardView.swift` | Store e configuração V1 | Schema/store V2 | Pendente | Pendente | Original preservada | Adaptar sem migração automática |
| Navegação iPhone/iPad | `ContentView.swift`, `PhoneNavigationComponents`, `SidebarNavigationComponents` | Estado e consultas V1 | ViewModels V2 por área | Pendente | Pendente | Original preservada | Integrar sem nova root |
| Conta corrente | `ContentView.swift`, `MonthPage`, `TransactionCard` | `MoneyTransaction`, `@Query` e cálculos históricos | `CurrentAccountV2Repository`, `CurrentAccountV2ViewModel`, serviços V2 | Pendente | Pendente | Original preservada | Primeiro ecrã de integração |
| Adicionar despesa | `TransactionEditor.swift`, componentes de edição | Entidades V1 e gravação direta | `DatabaseV2TransactionService` | Pendente | Pendente | Original preservada | Adaptar request e DTO |
| Adicionar rendimento | `TransactionEditor.swift`, fluxos de rendimento | Entidades V1 e gravação direta | `DatabaseV2TransactionService` | Pendente | Pendente | Original preservada | Preservar estados e validações |
| Pagamentos e recebimentos | `ContentView.swift`, `PaymentTutorial.swift` | Pagamentos V1 | `DatabaseV2PaymentService` | Pendente | Pendente | Original preservada | Validar parcial, total e reversão |
| Filtros e ordenação | `CurrentAccountFilterView` em `ContentView.swift` | Filtros sobre entidades V1 | DTOs V2 por período | Pendente | Pendente | Original preservada | Reproduzir todos os filtros |
| Calendário | `CurrentAccountCalendarViews.swift`, `CurrentAccountCalendarData.swift` | Consulta V1 por dia | Repositório V2 por período | Pendente | Pendente | Original preservada | Validar iPhone e sidebar |
| Hoje | `ContentView.swift`, componentes de estado diário | Movimentos V1 e cálculos diários | Repositório V2 por período/data | Pendente | Pendente | Original preservada | Integrar após conta corrente |
| Análises e gráficos | `Analytics*.swift`, `MoneyCalculationService.swift` | Agregações e históricos V1 | `MonthlySummaryV2`, serviços de resumo | Pendente | Pendente | Original preservada | Comparar totais e gráficos |
| Insights e previsões | `AnalyticsAdviceCarousel.swift`, `AnalyticsSavingsPotentialComponents.swift` | Cálculos V1 | Serviços financeiros V2 | Pendente | Pendente | Original preservada | Validar regras financeiras |
| Gestão | `ManagementOverviewComponents.swift` | Consultas V1 de gestão | Repositórios V2 específicos | Pendente | Pendente | Original preservada | Integrar navegação original |
| Contas e transferências | `AccountsViews.swift` | Modelos e operações V1 | `DatabaseV2TransferService`, repositórios de contas | Pendente | Pendente | Original preservada | Validar atomicidade |
| Créditos | `CreditViews.swift`, `CreditDomain.swift` | Modelos e históricos V1 | `DatabaseV2AssetMovementService` | Pendente | Pendente | Original preservada | Preservar amortizações e históricos |
| Poupanças | `SavingsViews.swift` | Modelos e históricos V1 | `DatabaseV2AssetMovementService` | Pendente | Pendente | Original preservada | Preservar movimentos e saldos |
| Planeamentos | `PlanningViews.swift` | Modelos e movimentos V1 | `DatabaseV2PlanningService` | Pendente | Pendente | Original preservada | Validar fecho e movimentos |
| Recorrências | `SettingsEditor.swift`, `RecurringSetupTutorial.swift` | Recorrências V1 | `DatabaseV2RecurrenceService`, exclusões | Pendente | Pendente | Original preservada | Materializar janela de 12 meses |
| Definições | `SettingsEditor.swift` | Preferências e configurações V1 | Serviços V2 e `AppStorage` quando apropriado | Pendente | Pendente | Original preservada | Não remover opções |
| Backups | fluxos originais de backup/restore | Store V1 | `DatabaseV2BackupService` | Pendente | Pendente | Original preservada | Validar em store isolada |
| Segurança | `AppLockView.swift`, notificações e permissões | Estado/configuração V1 | Serviços V2 sem dados pessoais | Pendente | Pendente | Original preservada | Regressão de segurança |
| Traduções e assets | `AppStrings.swift`, `Assets.xcassets` | Nenhuma | Nenhum | N/A | Pendente | Original preservada | Não alterar identidade |

## Regra de avanço

Uma linha só pode ser marcada como concluída depois de validar dados financeiros, operações, comportamento e equivalência visual. Compilar não constitui paridade. Os testes e screenshots devem ser registados em `DATABASE_MIGRATION_PROGRESS.md`.
