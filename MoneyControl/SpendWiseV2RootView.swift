import Foundation
import Observation
import SwiftData
import SwiftUI

@MainActor
@Observable
final class SpendWiseV2ApplicationModel {
    let context: ModelContext
    let repositories: DatabaseV2RepositoryContext
    let recurrence: RecurrenceGenerationServiceV2
    let payments: PaymentServiceV2
    let summaries: MonthlySummaryServiceV2
    let assets: AssetMovementServiceV2
    let planningService: PlanningServiceV2
    let transactionService: MonthlyTransactionServiceV2
    let recurringService: RecurringTransactionServiceV2
    let transferService: TransferServiceV2

    var periodKey: Int
    var transactions: [MonthlyTransactionV2] = []
    var recurringTransactions: [RecurringTransactionV2] = []
    var summary: MonthlySummaryV2?
    var annualSummaries: [MonthlySummaryV2] = []
    var accounts: [SpendAccountV2] = []
    var creditAccounts: [CreditAccountV2] = []
    var savingAccounts: [SavingAccountV2] = []
    var plannings: [PlanningV2] = []
    var errorMessage: String?

    init(context: ModelContext, calendar: Calendar = .autoupdatingCurrent) {
        self.context = context
        self.repositories = DatabaseV2RepositoryContext(context: context)
        self.recurrence = RecurrenceGenerationServiceV2(context: context, calendar: calendar)
        self.payments = PaymentServiceV2(context: context)
        self.summaries = MonthlySummaryServiceV2(context: context)
        self.assets = AssetMovementServiceV2(context: context)
        self.planningService = PlanningServiceV2(context: context)
        self.transactionService = MonthlyTransactionServiceV2(context: context)
        self.recurringService = RecurringTransactionServiceV2(context: context, calendar: calendar)
        self.transferService = TransferServiceV2(context: context)
        let now = Date()
        let components = calendar.dateComponents([.year, .month], from: now)
        self.periodKey = (components.year ?? 0) * 100 + (components.month ?? 0)
    }

    func refresh() {
        do {
            try recurrence.ensureCurrentWindow()
            let year = periodKey / 100
            let month = periodKey % 100
            let period = try repositories.periods.periodOrCreate(
                periodKey: periodKey,
                year: year,
                month: month
            )
            if try repositories.summaries.summary(periodKey: periodKey) == nil {
                try summaries.rebuildSummary(periodKey: periodKey, openingBalanceMinorUnits: totalAccountBalance)
            }
            summary = try repositories.summaries.summary(periodKey: periodKey)
            let yearStart = (periodKey / 100) * 100 + 1
            let yearEnd = yearStart + 99
            annualSummaries = try context.fetch(FetchDescriptor<MonthlySummaryV2>(
                predicate: #Predicate { $0.periodKey >= yearStart && $0.periodKey <= yearEnd },
                sortBy: [SortDescriptor(\.periodKey)]
            ))
            transactions = try repositories.transactions.transactions(periodKey: periodKey, limit: 500)
            recurringTransactions = try context.fetch(FetchDescriptor<RecurringTransactionV2>(
                sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
            ))
            accounts = try repositories.spendAccounts.accounts()
            creditAccounts = try repositories.creditAccounts.accounts()
            savingAccounts = try repositories.savingAccounts.accounts()
            plannings = try repositories.plannings.plannings()
            _ = period
            errorMessage = nil
        } catch {
            errorMessage = String(describing: error)
        }
    }

    func moveMonth(by offset: Int) {
        var calendar = Calendar.autoupdatingCurrent
        guard let date = calendar.date(from: DateComponents(year: periodKey / 100, month: periodKey % 100)),
              let moved = calendar.date(byAdding: .month, value: offset, to: date) else { return }
        let components = calendar.dateComponents([.year, .month], from: moved)
        periodKey = (components.year ?? 0) * 100 + (components.month ?? 0)
        refresh()
    }

    func createTransaction(description: String, amountText: String, kind: String, category: String?) {
        guard let amount = Int64(amountText.replacingOccurrences(of: ",", with: ".")),
              amount > 0 else {
            errorMessage = "Introduza um valor inteiro em unidades monetárias mínimas."
            return
        }
        do {
            let year = periodKey / 100
            let month = periodKey % 100
            let period = try repositories.periods.periodOrCreate(periodKey: periodKey, year: year, month: month)
            let id = UUID()
            let identity = "manual::\(id.uuidString)"
            let transaction = MonthlyTransactionV2(
                occurrenceIdentity: identity,
                periodID: period.id,
                periodKey: periodKey,
                occurrenceKey: identity,
                scheduledDate: Date(),
                descriptionText: description,
                scheduledAmountMinorUnits: amount,
                currencyCode: accounts.first?.currencyCode ?? "EUR",
                kind: kind,
                category: category,
                accountID: accounts.first?.id
            )
            context.insert(transaction)
            try summaries.rebuildSummary(periodKey: periodKey, openingBalanceMinorUnits: totalAccountBalance)
            try context.save()
            refresh()
        } catch {
            context.rollback()
            errorMessage = String(describing: error)
        }
    }

    func updateTransaction(_ transaction: MonthlyTransactionV2, description: String, amountText: String, kind: String, category: String?) {
        guard let amount = Int64(amountText), amount > 0 else {
            errorMessage = "Valor inválido."
            return
        }
        do {
            try transactionService.update(
                transactionID: transaction.id,
                description: description,
                amountMinorUnits: amount,
                kind: kind,
                category: category,
                scheduledDate: transaction.scheduledDate,
                accountID: transaction.accountID
            )
            refresh()
        } catch {
            errorMessage = String(describing: error)
        }
    }

    func deleteTransaction(_ transaction: MonthlyTransactionV2) {
        do {
            try transactionService.delete(transactionID: transaction.id)
            refresh()
        } catch {
            errorMessage = String(describing: error)
        }
    }

    func reverseLastPayment(for transaction: MonthlyTransactionV2) {
        do {
            guard let movement = try context.fetch(
                FetchDescriptor<AccountMovementV2>(
                    sortBy: [SortDescriptor(\.occurredAt, order: .reverse)]
                )
            ).first(where: { $0.transactionID == transaction.id }) else {
                errorMessage = "Não existe pagamento para anular."
                return
            }
            try transactionService.reversePayment(effectID: movement.effectID)
            refresh()
        } catch {
            errorMessage = String(describing: error)
        }
    }

    func createRecurring(
        description: String,
        amountText: String,
        kind: String,
        frequency: String,
        day: Int
    ) {
        guard let amount = Int64(amountText), amount > 0 else {
            errorMessage = "Valor inválido."
            return
        }
        do {
            _ = try recurringService.create(
                startsAt: Date(),
                endsAt: nil,
                frequency: frequency,
                occurrenceDay: day,
                occurrenceWeekday: nil,
                description: description,
                amountMinorUnits: amount,
                currencyCode: accounts.first?.currencyCode ?? "EUR",
                kind: kind,
                category: nil,
                accountID: accounts.first?.id,
                budgetPeriodRule: nil
            )
            refresh()
        } catch {
            errorMessage = String(describing: error)
        }
    }

    func updateRecurring(_ recurring: RecurringTransactionV2, description: String, amountText: String, kind: String, frequency: String, day: Int) {
        guard let amount = Int64(amountText), amount > 0 else {
            errorMessage = "Valor inválido."
            return
        }
        do {
            try recurringService.update(
                id: recurring.id,
                description: description,
                amountMinorUnits: amount,
                frequency: frequency,
                occurrenceDay: day,
                occurrenceWeekday: nil,
                endsAt: recurring.endsAt,
                kind: kind,
                category: recurring.category
            )
            refresh()
        } catch {
            errorMessage = String(describing: error)
        }
    }

    func deactivateRecurring(_ recurring: RecurringTransactionV2) {
        do {
            try recurringService.deactivate(id: recurring.id)
            refresh()
        } catch {
            errorMessage = String(describing: error)
        }
    }

    func createAccount(name: String, initialBalanceText: String, currencyCode: String = "EUR") {
        guard let balance = Int64(initialBalanceText) else {
            errorMessage = "Saldo inválido."
            return
        }
        do {
            context.insert(SpendAccountV2(
                name: name,
                currencyCode: currencyCode,
                minorUnitScale: 2,
                initialBalanceMinorUnits: balance
            ))
            try context.save()
            refresh()
        } catch {
            context.rollback()
            errorMessage = String(describing: error)
        }
    }

    func transfer(amountText: String, from source: SpendAccountV2, to destination: SpendAccountV2) {
        guard let amount = Int64(amountText), amount > 0 else {
            errorMessage = "Valor inválido."
            return
        }
        do {
            try transferService.transfer(
                amountMinorUnits: amount,
                from: source.id,
                to: destination.id,
                operationID: "transfer::\(UUID().uuidString)"
            )
            refresh()
        } catch {
            errorMessage = String(describing: error)
        }
    }

    func recordCreditMovement(_ account: CreditAccountV2, amountText: String, kind: String) {
        guard let amount = Int64(amountText), amount != 0 else {
            errorMessage = "Valor inválido."
            return
        }
        do {
            try assets.recordCreditMovement(
                accountID: account.id,
                amountMinorUnits: amount,
                kind: kind,
                operationID: "credit-operation::\(UUID().uuidString)",
                effectID: "credit-effect::\(UUID().uuidString)"
            )
            refresh()
        } catch {
            errorMessage = String(describing: error)
        }
    }

    func recordSavingMovement(_ account: SavingAccountV2, amountText: String, kind: String) {
        guard let amount = Int64(amountText), amount != 0 else {
            errorMessage = "Valor inválido."
            return
        }
        do {
            try assets.recordSavingMovement(
                accountID: account.id,
                amountMinorUnits: amount,
                kind: kind,
                operationID: "saving-operation::\(UUID().uuidString)",
                effectID: "saving-effect::\(UUID().uuidString)"
            )
            refresh()
        } catch {
            errorMessage = String(describing: error)
        }
    }

    func pay(transaction: MonthlyTransactionV2, amountText: String) {
        guard let accountID = transaction.accountID ?? accounts.first?.id,
              let amount = Int64(amountText),
              amount > 0 else {
            errorMessage = "É necessária uma conta e um valor válido."
            return
        }
        do {
            try payments.recordPayment(
                transactionID: transaction.id,
                accountID: accountID,
                amountMinorUnits: amount,
                operationID: "payment::\(UUID().uuidString)",
                effectID: "payment-effect::\(UUID().uuidString)"
            )
            refresh()
        } catch {
            errorMessage = String(describing: error)
        }
    }

    func createCredit(name: String) {
        do {
            context.insert(CreditAccountV2(name: name, currencyCode: "EUR"))
            try context.save()
            refresh()
        } catch {
            context.rollback()
            errorMessage = String(describing: error)
        }
    }

    func createSaving(name: String) {
        do {
            context.insert(SavingAccountV2(name: name, currencyCode: "EUR"))
            try context.save()
            refresh()
        } catch {
            context.rollback()
            errorMessage = String(describing: error)
        }
    }

    func createPlanning(name: String, targetText: String) {
        guard let target = Int64(targetText), target > 0 else {
            errorMessage = "Objetivo inválido."
            return
        }
        do {
            _ = try planningService.createPlanning(
                name: name,
                currencyCode: "EUR",
                targetAmountMinorUnits: target
            )
            refresh()
        } catch {
            errorMessage = String(describing: error)
        }
    }

    func recordPlanningMovement(_ planning: PlanningV2, amountText: String, kind: String) {
        guard let amount = Int64(amountText), amount != 0 else {
            errorMessage = "Valor inválido."
            return
        }
        do {
            try planningService.recordMovement(
                planningID: planning.id,
                planningItemID: nil,
                amountMinorUnits: amount,
                currencyCode: accounts.first?.currencyCode ?? "EUR",
                kind: kind,
                operationID: "planning-operation::\(UUID().uuidString)",
                effectID: "planning-effect::\(UUID().uuidString)"
            )
            refresh()
        } catch {
            errorMessage = String(describing: error)
        }
    }

    func closePlanning(_ planning: PlanningV2) {
        do {
            try planningService.closePlanning(id: planning.id)
            refresh()
        } catch {
            errorMessage = String(describing: error)
        }
    }

    private var totalAccountBalance: Int64 {
        accounts.reduce(0) { $0 + $1.currentBalanceMinorUnits }
    }
}

struct SpendWiseV2RootView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var model: SpendWiseV2ApplicationModel?
    @State private var selectedTab = 0
    @State private var showsTransactionForm = false
    @State private var showsAccountForm = false
    @State private var showsCreditForm = false
    @State private var showsSavingForm = false
    @State private var showsPlanningForm = false

    var body: some View {
        Group {
            if let model {
                TabView(selection: $selectedTab) {
                    V2CurrentAccountScreen(model: model, showsTransactionForm: $showsTransactionForm)
                        .tabItem { Label("Conta", systemImage: "list.bullet.rectangle") }
                        .tag(0)
                    V2AccountsScreen(model: model, showsAccountForm: $showsAccountForm)
                        .tabItem { Label("Contas", systemImage: "banknote") }
                        .tag(1)
                    V2CreditsScreen(model: model, showsCreditForm: $showsCreditForm)
                        .tabItem { Label("Créditos", systemImage: "creditcard") }
                        .tag(2)
                    V2SavingsScreen(model: model, showsSavingForm: $showsSavingForm)
                        .tabItem { Label("Poupanças", systemImage: "leaf") }
                        .tag(3)
                    V2PlanningScreen(model: model, showsPlanningForm: $showsPlanningForm)
                        .tabItem { Label("Planeamentos", systemImage: "target") }
                        .tag(4)
                    V2RecurrencesScreen(model: model)
                        .tabItem { Label("Recorrências", systemImage: "arrow.triangle.2.circlepath") }
                        .tag(5)
                    V2AnalyticsScreen(model: model)
                        .tabItem { Label("Análises", systemImage: "chart.bar.xaxis") }
                        .tag(6)
                    V2BackupRestoreScreen()
                        .tabItem { Label("Restore", systemImage: "arrow.clockwise.icloud") }
                        .tag(7)
                }
                .task {
                    model.refresh()
                }
                .alert("Erro", isPresented: Binding(
                    get: { model.errorMessage != nil },
                    set: { if !$0 { model.errorMessage = nil } }
                )) {
                    Button("OK") { model.errorMessage = nil }
                } message: {
                    Text(model.errorMessage ?? "")
                }
            } else {
                ProgressView()
            }
        }
        .onAppear {
            if model == nil {
                model = SpendWiseV2ApplicationModel(context: modelContext)
            }
        }
    }
}

private struct V2CurrentAccountScreen: View {
    let model: SpendWiseV2ApplicationModel
    @Binding var showsTransactionForm: Bool
    @State private var paymentTransaction: MonthlyTransactionV2?
    @State private var editingTransaction: MonthlyTransactionV2?
    @State private var paymentAmount = ""
    @State private var searchText = ""
    @State private var showsOnlyUnpaid = false
    @State private var sortNewestFirst = true
    @State private var showsRecurringForm = false
    @State private var showsCalendar = false
    @State private var showsFilterSheet = false
    @State private var newTransactionKind = "expense"
    @State private var paymentFilter = "all"
    @State private var incomeFilter = "all"
    @State private var categoryFilter = ""
    @State private var filtersAffectCards = false

    private var visibleTransactions: [MonthlyTransactionV2] {
        let filtered = model.transactions.filter { transaction in
            let isIncome = transaction.kind == "income"
            let isPaid = transaction.paidOrReceivedAmountMinorUnits >= transaction.scheduledAmountMinorUnits
            let matchesSearch = searchText.isEmpty
                || transaction.descriptionText.localizedCaseInsensitiveContains(searchText)
                || (transaction.category?.localizedCaseInsensitiveContains(searchText) ?? false)
            let matchesPayment = paymentFilter == "all"
                || (paymentFilter == "paid" && isPaid)
                || (paymentFilter == "unpaid" && !isPaid)
            let matchesIncome = incomeFilter == "all"
                || (incomeFilter == "received" && isIncome && isPaid)
                || (incomeFilter == "pending" && isIncome && !isPaid)
            let matchesCategory = categoryFilter.isEmpty
                || (transaction.category?.localizedCaseInsensitiveContains(categoryFilter) ?? false)
            return matchesSearch && matchesPayment && matchesIncome && matchesCategory
        }
        return filtered.sorted {
            if sortNewestFirst { return $0.scheduledDate > $1.scheduledDate }
            return $0.scheduledDate < $1.scheduledDate
        }
    }

    private var cardTransactions: [MonthlyTransactionV2] {
        filtersAffectCards ? visibleTransactions : model.transactions
    }

    private var activeFilterCount: Int {
        [paymentFilter != "all", incomeFilter != "all", !categoryFilter.isEmpty, !searchText.isEmpty].filter { $0 }.count
    }

    private func total(for kind: String, in transactions: [MonthlyTransactionV2]) -> Int64 {
        transactions.filter { $0.kind == kind }.reduce(0) { $0 + $1.scheduledAmountMinorUnits }
    }

    private var periodDate: Date {
        Calendar.current.date(from: DateComponents(year: model.periodKey / 100, month: model.periodKey % 100)) ?? .now
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    V2MonthHeader(
                        date: periodDate,
                        onPrevious: { model.moveMonth(by: -1) },
                        onNext: { model.moveMonth(by: 1) }
                    )

                    if let summary = model.summary {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            V2SummaryTile(title: "Saldo disponível", value: summary.actualClosingBalanceMinorUnits ?? summary.openingBalanceMinorUnits, color: AppPalette.mediumBlue, icon: "banknote")
                            V2SummaryTile(title: "Por gastar", value: summary.projectedClosingBalanceMinorUnits, color: AppPalette.primary, icon: "chart.line.uptrend.xyaxis")
                            V2SummaryTile(title: "Rendimentos", value: filtersAffectCards ? total(for: "income", in: cardTransactions) : summary.projectedIncomeMinorUnits, color: AppPalette.positive, icon: "arrow.down.circle")
                            V2SummaryTile(title: "Despesas", value: filtersAffectCards ? total(for: "expense", in: cardTransactions) : summary.projectedExpensesMinorUnits, color: AppPalette.purple, icon: "arrow.up.circle")
                        }
                        .padding(.horizontal)
                    }

                    Picker("Vista", selection: $showsCalendar) {
                        Text("Lista").tag(false)
                        Text("Calendário").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)

                    if showsCalendar {
                        V2TransactionCalendar(month: periodDate, transactions: visibleTransactions)
                    } else {
                        VStack(spacing: 10) {
                            ForEach(visibleTransactions, id: \.id) { transaction in
                                V2TransactionCard(
                                    transaction: transaction,
                                    onPay: {
                                        paymentTransaction = transaction
                                        paymentAmount = "\(transaction.scheduledAmountMinorUnits - transaction.paidOrReceivedAmountMinorUnits)"
                                    },
                                    onEdit: { editingTransaction = transaction },
                                    onDelete: { model.deleteTransaction(transaction) },
                                    onReverse: { model.reverseLastPayment(for: transaction) }
                                )
                            }
                        }
                        .padding(.horizontal)
                    }
                }
                .padding(.vertical, 8)
            }
            .background(AppPalette.appBackground)
            .searchable(text: $searchText, prompt: "Descrição ou categoria")
            .navigationTitle("Conta corrente")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { model.refresh() } label: { Image(systemName: "arrow.clockwise") }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            showsFilterSheet = true
                        } label: {
                            Label(activeFilterCount == 0 ? "Filtros" : "Filtros (\(activeFilterCount))", systemImage: "line.3.horizontal.decrease.circle")
                        }
                        Toggle("Apenas por pagar", isOn: $showsOnlyUnpaid)
                        Toggle("Aplicar filtros aos cartões", isOn: $filtersAffectCards)
                        Button(sortNewestFirst ? "Mais antigos primeiro" : "Mais recentes primeiro") {
                            sortNewestFirst.toggle()
                        }
                        Divider()
                        Button("Nova despesa") {
                            newTransactionKind = "expense"
                            showsTransactionForm = true
                        }
                        Button("Novo rendimento") {
                            newTransactionKind = "income"
                            showsTransactionForm = true
                        }
                        Button("Nova recorrência") { showsRecurringForm = true }
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                    }
                    Button { showsTransactionForm = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $showsTransactionForm) {
                V2TransactionForm(initialKind: newTransactionKind) { description, amount, kind, category in
                    model.createTransaction(description: description, amountText: amount, kind: kind, category: category)
                }
            }
            .sheet(item: $editingTransaction) { transaction in
                V2TransactionForm(transaction: transaction) { description, amount, kind, category in
                    model.updateTransaction(transaction, description: description, amountText: amount, kind: kind, category: category)
                    editingTransaction = nil
                }
            }
            .sheet(isPresented: $showsRecurringForm) {
                V2RecurringForm { description, amount, kind, frequency, day in
                    model.createRecurring(description: description, amountText: amount, kind: kind, frequency: frequency, day: day)
                    showsRecurringForm = false
                }
            }
            .sheet(isPresented: $showsFilterSheet) {
                V2FilterSheet(
                    paymentFilter: $paymentFilter,
                    incomeFilter: $incomeFilter,
                    categoryFilter: $categoryFilter,
                    filtersAffectCards: $filtersAffectCards
                )
            }
            .sheet(item: $paymentTransaction) { transaction in
                V2PaymentForm(transaction: transaction, amount: $paymentAmount) {
                    model.pay(transaction: transaction, amountText: paymentAmount)
                    paymentTransaction = nil
                }
            }
        }
    }
}

private struct V2FilterSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var paymentFilter: String
    @Binding var incomeFilter: String
    @Binding var categoryFilter: String
    @Binding var filtersAffectCards: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section("Estado das despesas") {
                    Picker("Pagamentos", selection: $paymentFilter) {
                        Text("Todos").tag("all")
                        Text("Pagos").tag("paid")
                        Text("Por pagar").tag("unpaid")
                    }
                    .pickerStyle(.segmented)
                }
                Section("Rendimentos") {
                    Picker("Recebimentos", selection: $incomeFilter) {
                        Text("Todos").tag("all")
                        Text("Recebidos").tag("received")
                        Text("Por receber").tag("pending")
                    }
                    .pickerStyle(.segmented)
                }
                Section("Categoria") {
                    TextField("Nome da categoria", text: $categoryFilter)
                    Toggle("Aplicar aos cartões de resumo", isOn: $filtersAffectCards)
                }
            }
            .navigationTitle("Filtros")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Limpar") {
                        paymentFilter = "all"
                        incomeFilter = "all"
                        categoryFilter = ""
                        filtersAffectCards = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Concluído") { dismiss() }
                }
            }
        }
    }
}

private struct V2MonthHeader: View {
    let date: Date
    let onPrevious: () -> Void
    let onNext: () -> Void

    var body: some View {
        HStack {
            Button(action: onPrevious) { Image(systemName: "chevron.left") }
            Spacer()
            VStack(spacing: 2) {
                Text(date.formatted(.dateTime.month(.wide).year()))
                    .font(.title2.bold())
                if Calendar.current.isDate(date, equalTo: .now, toGranularity: .month) {
                    Text("Mês atual").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button(action: onNext) { Image(systemName: "chevron.right") }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
        .padding(.horizontal)
    }
}

private struct V2SummaryTile: View {
    let title: String
    let value: Int64
    let color: Color
    let icon: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon).foregroundStyle(color)
                Spacer()
                Text(title).font(.caption).foregroundStyle(.secondary)
            }
            Text(String(value)).font(.title3.bold())
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(color.opacity(0.18), lineWidth: 1))
    }
}

private struct V2TransactionCard: View {
    let transaction: MonthlyTransactionV2
    let onPay: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onReverse: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: transaction.kind == "income" ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
                .font(.title2)
                .foregroundStyle(transaction.kind == "income" ? AppPalette.positive : AppPalette.primary)
            VStack(alignment: .leading, spacing: 3) {
                Text(transaction.descriptionText).font(.headline)
                Text(transaction.category ?? transaction.scheduledDate.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(transaction.status).font(.caption2).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 6) {
                Text(String(transaction.scheduledAmountMinorUnits)).font(.headline)
                if transaction.paidOrReceivedAmountMinorUnits < transaction.scheduledAmountMinorUnits {
                    Button("Registar", action: onPay).buttonStyle(.borderedProminent)
                } else {
                    Button("Anular", action: onReverse).font(.caption)
                }
            }
        }
        .padding(14)
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
        .contextMenu {
            Button("Editar", action: onEdit)
            Button("Eliminar", role: .destructive, action: onDelete)
        }
    }
}

private struct V2TransactionCalendar: View {
    let month: Date
    let transactions: [MonthlyTransactionV2]
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    var body: some View {
        let calendar = Calendar.current
        let firstDay = calendar.dateInterval(of: .month, for: month)?.start ?? month
        let days = Array(calendar.range(of: .day, in: .month, for: month) ?? 1..<32)
        let leading = calendar.component(.weekday, from: firstDay) - calendar.firstWeekday
        let offset = (leading + 7) % 7
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(0..<offset, id: \.self) { _ in Color.clear.frame(height: 34) }
            ForEach(days, id: \.self) { day in
                let dayTransactions = transactions.filter { calendar.component(.day, from: $0.scheduledDate) == day }
                VStack(spacing: 3) {
                    Text(String(day)).font(.caption.bold())
                    HStack(spacing: 2) {
                        if dayTransactions.contains(where: { $0.kind == "income" }) { Circle().fill(AppPalette.positive).frame(width: 6, height: 6) }
                        if dayTransactions.contains(where: { $0.kind == "expense" }) { Circle().fill(AppPalette.primary).frame(width: 6, height: 6) }
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 42)
                .background(.background, in: RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
        .padding(.horizontal)
    }
}

private struct V2AnalyticsScreen: View {
    let model: SpendWiseV2ApplicationModel

    private var projectedIncome: Int64 {
        model.annualSummaries.reduce(0) { $0 + $1.projectedIncomeMinorUnits }
    }

    private var projectedExpenses: Int64 {
        model.annualSummaries.reduce(0) { $0 + $1.projectedExpensesMinorUnits }
    }

    private var actualExpenses: Int64 {
        model.annualSummaries.reduce(0) { $0 + $1.paidExpensesMinorUnits }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    V2AnalyticsHero(year: model.periodKey / 100)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        V2SummaryTile(title: "Rendimentos previstos", value: projectedIncome, color: AppPalette.positive, icon: "arrow.down.circle")
                        V2SummaryTile(title: "Despesas previstas", value: projectedExpenses, color: AppPalette.primary, icon: "arrow.up.circle")
                        V2SummaryTile(title: "Despesas pagas", value: actualExpenses, color: AppPalette.purple, icon: "checkmark.circle")
                        V2SummaryTile(title: "Saldo projetado", value: model.annualSummaries.last?.projectedClosingBalanceMinorUnits ?? 0, color: AppPalette.mediumBlue, icon: "chart.line.uptrend.xyaxis")
                    }
                    .padding(.horizontal)
                    ForEach(model.annualSummaries, id: \.id) { summary in
                        HStack {
                            Text(String(summary.periodKey))
                                .font(.headline)
                            Spacer()
                            VStack(alignment: .trailing) {
                                Text("Previsto \(summary.projectedClosingBalanceMinorUnits)")
                                Text("Real \(summary.actualClosingBalanceMinorUnits ?? 0)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding()
                        .background(.background, in: RoundedRectangle(cornerRadius: 16))
                    }
                    .padding(.horizontal)
                }
                .padding(.vertical)
            }
            .background(AppPalette.appBackground)
            .navigationTitle("Análises")
        }
    }
}

private struct V2AnalyticsHero: View {
    let year: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Visão anual")
                .font(.title2.bold())
            Text("Resumo persistido de \(year)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(
            LinearGradient(
                colors: [AppPalette.mediumBlue.opacity(0.18), AppPalette.purple.opacity(0.12)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 22)
        )
        .padding(.horizontal)
    }
}

private struct V2RecurrencesScreen: View {
    let model: SpendWiseV2ApplicationModel
    @State private var showsForm = false
    @State private var editingRecurring: RecurringTransactionV2?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 10) {
                    if model.recurringTransactions.isEmpty {
                        V2EmptyAreaCard(title: "Sem recorrências", message: "Crie uma recorrência para materializar ocorrências futuras.")
                    } else {
                        ForEach(model.recurringTransactions, id: \.id) { recurring in
                            Button {
                                editingRecurring = recurring
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Image(systemName: "arrow.triangle.2.circlepath")
                                            .foregroundStyle(recurring.status == "active" ? AppPalette.primary : .secondary)
                                        Text(recurring.descriptionText).font(.headline)
                                        Spacer()
                                        Text(String(recurring.amountMinorUnits)).font(.headline)
                                    }
                                    Text("\(recurring.frequency) · dia \(recurring.occurrenceDay ?? 1) · \(recurring.status)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(.background, in: RoundedRectangle(cornerRadius: 16))
                            }
                            .buttonStyle(.plain)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                if recurring.status == "active" {
                                    Button(role: .destructive) {
                                        model.deactivateRecurring(recurring)
                                    } label: {
                                        Label("Desativar", systemImage: "pause")
                                    }
                                }
                            }
                        }
                    }
                }
                .padding()
            }
            .background(AppPalette.appBackground)
            .navigationTitle("Recorrências")
            .toolbar {
                Button { showsForm = true } label: { Image(systemName: "plus") }
            }
            .sheet(isPresented: $showsForm) {
                V2RecurringForm { description, amount, kind, frequency, day in
                    model.createRecurring(description: description, amountText: amount, kind: kind, frequency: frequency, day: day)
                    showsForm = false
                }
            }
            .sheet(item: $editingRecurring) { recurring in
                V2RecurringForm(recurring: recurring) { description, amount, kind, frequency, day in
                    model.updateRecurring(recurring, description: description, amountText: amount, kind: kind, frequency: frequency, day: day)
                    editingRecurring = nil
                }
            }
        }
    }
}

private struct V2AccountsScreen: View {
    let model: SpendWiseV2ApplicationModel
    @Binding var showsAccountForm: Bool
    @State private var showsTransferForm = false

    var body: some View {
        NavigationStack {
            List(model.accounts, id: \.id) { account in
                LabeledContent(account.name, value: "\(account.currentBalanceMinorUnits) \(account.currencyCode)")
            }
            .navigationTitle("Contas")
            .toolbar {
                ToolbarItemGroup {
                    Button { showsTransferForm = true } label: { Image(systemName: "arrow.left.arrow.right") }
                    Button { showsAccountForm = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $showsAccountForm) {
                V2NameAmountForm(title: "Nova conta", amountLabel: "Saldo inicial") { name, amount in
                    model.createAccount(name: name, initialBalanceText: amount)
                }
            }
            .sheet(isPresented: $showsTransferForm) {
                V2TransferForm(accounts: model.accounts) { source, destination, amount in
                    model.transfer(amountText: amount, from: source, to: destination)
                    showsTransferForm = false
                }
            }
        }
    }
}

private struct V2CreditsScreen: View {
    let model: SpendWiseV2ApplicationModel
    @Binding var showsCreditForm: Bool
    @State private var movementAccount: CreditAccountV2?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    if model.creditAccounts.isEmpty {
                        V2EmptyAreaCard(title: "Sem créditos", message: "Adicione um crédito para acompanhar o saldo e os movimentos.")
                    } else {
                        ForEach(model.creditAccounts, id: \.id) { account in
                            V2AssetCard(
                                title: account.name,
                                subtitle: "Saldo atual · \(account.currencyCode)",
                                amount: account.currentBalanceMinorUnits,
                                color: AppPalette.positive,
                                icon: "creditcard.fill",
                                actionTitle: "Registar movimento"
                            ) {
                                movementAccount = account
                            }
                        }
                    }
                }
                .padding()
            }
            .background(AppPalette.appBackground)
            .navigationTitle("Créditos")
            .toolbar { Button { showsCreditForm = true } label: { Image(systemName: "plus") } }
            .sheet(isPresented: $showsCreditForm) {
                V2NameOnlyForm(title: "Novo crédito") { model.createCredit(name: $0) }
            }
            .sheet(item: $movementAccount) { account in
                V2MovementForm(title: "Movimento de crédito") { amount, kind in
                    model.recordCreditMovement(account, amountText: amount, kind: kind)
                    movementAccount = nil
                }
            }
        }
    }
}

private struct V2SavingsScreen: View {
    let model: SpendWiseV2ApplicationModel
    @Binding var showsSavingForm: Bool
    @State private var movementAccount: SavingAccountV2?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    if model.savingAccounts.isEmpty {
                        V2EmptyAreaCard(title: "Sem poupanças", message: "Adicione uma poupança para acompanhar depósitos e levantamentos.")
                    } else {
                        ForEach(model.savingAccounts, id: \.id) { account in
                            V2AssetCard(
                                title: account.name,
                                subtitle: "Saldo atual · \(account.currencyCode)",
                                amount: account.currentBalanceMinorUnits,
                                color: AppPalette.mintSurface,
                                icon: "leaf.fill",
                                actionTitle: "Registar movimento"
                            ) {
                                movementAccount = account
                            }
                        }
                    }
                }
                .padding()
            }
            .background(AppPalette.appBackground)
            .navigationTitle("Poupanças")
            .toolbar { Button { showsSavingForm = true } label: { Image(systemName: "plus") } }
            .sheet(isPresented: $showsSavingForm) {
                V2NameOnlyForm(title: "Nova poupança") { model.createSaving(name: $0) }
            }
            .sheet(item: $movementAccount) { account in
                V2MovementForm(title: "Movimento de poupança") { amount, kind in
                    model.recordSavingMovement(account, amountText: amount, kind: kind)
                    movementAccount = nil
                }
            }
        }
    }
}

private struct V2AssetCard: View {
    let title: String
    let subtitle: String
    let amount: Int64
    let color: Color
    let icon: String
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(color)
                Spacer()
                Text(String(amount))
                    .font(.title2.bold())
            }
            Text(title).font(.headline)
            Text(subtitle).font(.caption).foregroundStyle(.secondary)
            Button(actionTitle, action: action)
                .buttonStyle(.borderedProminent)
                .tint(color)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(color.opacity(0.25), lineWidth: 1))
    }
}

private struct V2EmptyAreaCard: View {
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "tray")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text(title).font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(32)
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
    }
}

private struct V2PlanningScreen: View {
    let model: SpendWiseV2ApplicationModel
    @Binding var showsPlanningForm: Bool
    @State private var movementPlanning: PlanningV2?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    if model.plannings.isEmpty {
                        V2EmptyAreaCard(title: "Sem planeamentos", message: "Crie um objetivo para acompanhar a evolução.")
                    } else {
                        ForEach(model.plannings, id: \.id) { planning in
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Image(systemName: planning.status == "open" ? "target" : "checkmark.seal.fill")
                                        .font(.title2)
                                        .foregroundStyle(planning.status == "open" ? AppPalette.purple : AppPalette.positive)
                                    VStack(alignment: .leading) {
                                        Text(planning.name).font(.headline)
                                        Text(planning.status == "open" ? "Em curso" : "Concluído")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                }
                                HStack(spacing: 10) {
                                    Button("Movimento") { movementPlanning = planning }
                                        .buttonStyle(.borderedProminent)
                                        .tint(AppPalette.purple)
                                    if planning.status == "open" {
                                        Button("Fechar") { model.closePlanning(planning) }
                                            .buttonStyle(.bordered)
                                    }
                                }
                            }
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.background, in: RoundedRectangle(cornerRadius: 20))
                            .overlay(RoundedRectangle(cornerRadius: 20).stroke(AppPalette.purple.opacity(0.2), lineWidth: 1))
                        }
                    }
                }
                .padding()
            }
            .background(AppPalette.appBackground)
            .navigationTitle("Planeamentos")
            .toolbar { Button { showsPlanningForm = true } label: { Image(systemName: "plus") } }
            .sheet(isPresented: $showsPlanningForm) {
                V2PlanningForm { name, target in model.createPlanning(name: name, targetText: target) }
            }
            .sheet(item: $movementPlanning) { planning in
                V2MovementForm(title: "Movimento de planeamento") { amount, kind in
                    model.recordPlanningMovement(planning, amountText: amount, kind: kind)
                    movementPlanning = nil
                }
            }
        }
    }
}

private struct V2TransactionForm: View {
    @Environment(\.dismiss) private var dismiss
    let transaction: MonthlyTransactionV2?
    let onSave: (String, String, String, String?) -> Void
    @State private var description: String
    @State private var amount: String
    @State private var kind: String
    @State private var category: String

    init(
        transaction: MonthlyTransactionV2? = nil,
        initialKind: String = "expense",
        onSave: @escaping (String, String, String, String?) -> Void
    ) {
        self.transaction = transaction
        self.onSave = onSave
        _description = State(initialValue: transaction?.descriptionText ?? "")
        _amount = State(initialValue: transaction.map { String($0.scheduledAmountMinorUnits) } ?? "")
        _kind = State(initialValue: transaction?.kind ?? initialKind)
        _category = State(initialValue: transaction?.category ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Descrição", text: $description)
                TextField("Valor em unidades mínimas", text: $amount)
                    .keyboardType(.numberPad)
                Picker("Tipo", selection: $kind) {
                    Text("Despesa").tag("expense")
                    Text("Rendimento").tag("income")
                }
                TextField("Categoria", text: $category)
            }
            .navigationTitle(transaction == nil ? "Novo movimento" : "Editar movimento")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        onSave(description, amount, kind, category.isEmpty ? nil : category)
                        dismiss()
                    }
                    .disabled(description.isEmpty || amount.isEmpty)
                }
            }
        }
    }
}

private struct V2RecurringForm: View {
    @Environment(\.dismiss) private var dismiss
    let recurring: RecurringTransactionV2?
    let onSave: (String, String, String, String, Int) -> Void
    @State private var description: String
    @State private var amount: String
    @State private var kind: String
    @State private var frequency: String
    @State private var day: Int

    init(recurring: RecurringTransactionV2? = nil, onSave: @escaping (String, String, String, String, Int) -> Void) {
        self.recurring = recurring
        self.onSave = onSave
        _description = State(initialValue: recurring?.descriptionText ?? "")
        _amount = State(initialValue: recurring.map { String($0.amountMinorUnits) } ?? "")
        _kind = State(initialValue: recurring?.kind ?? "expense")
        _frequency = State(initialValue: recurring?.frequency ?? "monthly")
        _day = State(initialValue: recurring?.occurrenceDay ?? 1)
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Descrição", text: $description)
                TextField("Valor em unidades mínimas", text: $amount)
                    .keyboardType(.numberPad)
                Picker("Tipo", selection: $kind) {
                    Text("Despesa").tag("expense")
                    Text("Rendimento").tag("income")
                }
                Picker("Periodicidade", selection: $frequency) {
                    Text("Semanal").tag("weekly")
                    Text("Mensal").tag("monthly")
                    Text("Trimestral").tag("quarterly")
                    Text("Semestral").tag("semiannual")
                    Text("Anual").tag("annual")
                }
                Stepper("Dia: \(day)", value: $day, in: 1...31)
            }
            .navigationTitle(recurring == nil ? "Nova recorrência" : "Editar recorrência")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        onSave(description, amount, kind, frequency, day)
                        dismiss()
                    }
                    .disabled(description.isEmpty || amount.isEmpty)
                }
            }
        }
    }
}

private struct V2TransferForm: View {
    @Environment(\.dismiss) private var dismiss
    let accounts: [SpendAccountV2]
    let onSave: (SpendAccountV2, SpendAccountV2, String) -> Void
    @State private var sourceIndex = 0
    @State private var destinationIndex = 0
    @State private var amount = ""

    var body: some View {
        NavigationStack {
            Form {
                if accounts.count >= 2 {
                    Picker("Origem", selection: $sourceIndex) {
                        ForEach(accounts.indices, id: \.self) { index in
                            Text(accounts[index].name).tag(index)
                        }
                    }
                    Picker("Destino", selection: $destinationIndex) {
                        ForEach(accounts.indices, id: \.self) { index in
                            Text(accounts[index].name).tag(index)
                        }
                    }
                    TextField("Valor", text: $amount).keyboardType(.numberPad)
                } else {
                    Text("Crie pelo menos duas contas para transferir.")
                }
            }
            .navigationTitle("Transferência")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        onSave(accounts[sourceIndex], accounts[destinationIndex], amount)
                        dismiss()
                    }
                    .disabled(accounts.count < 2 || sourceIndex == destinationIndex || amount.isEmpty)
                }
            }
        }
    }
}

private struct V2MovementForm: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let onSave: (String, String) -> Void
    @State private var amount = ""
    @State private var kind = "deposit"

    var body: some View {
        NavigationStack {
            Form {
                TextField("Valor (negativo para saída)", text: $amount).keyboardType(.numbersAndPunctuation)
                TextField("Tipo", text: $kind)
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { onSave(amount, kind); dismiss() }
                        .disabled(amount.isEmpty)
                }
            }
        }
    }
}

private struct V2PaymentForm: View {
    @Environment(\.dismiss) private var dismiss
    let transaction: MonthlyTransactionV2
    @Binding var amount: String
    let onSave: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Text(transaction.descriptionText)
                TextField("Valor", text: $amount)
                    .keyboardType(.numberPad)
            }
            .navigationTitle("Registar pagamento")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Guardar") { onSave(); dismiss() } }
            }
        }
    }
}

private struct V2NameOnlyForm: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let onSave: (String) -> Void
    @State private var name = ""

    var body: some View {
        NavigationStack {
            Form { TextField("Nome", text: $name) }
                .navigationTitle(title)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Guardar") { onSave(name); dismiss() }.disabled(name.isEmpty)
                    }
                }
        }
    }
}

private struct V2NameAmountForm: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let amountLabel: String
    let onSave: (String, String) -> Void
    @State private var name = ""
    @State private var amount = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nome", text: $name)
                TextField(amountLabel, text: $amount).keyboardType(.numberPad)
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { onSave(name, amount); dismiss() }
                        .disabled(name.isEmpty || amount.isEmpty)
                }
            }
        }
    }
}

private struct V2PlanningForm: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: (String, String) -> Void
    @State private var name = ""
    @State private var target = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nome", text: $name)
                TextField("Objetivo em unidades mínimas", text: $target).keyboardType(.numberPad)
            }
            .navigationTitle("Novo planeamento")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { onSave(name, target); dismiss() }
                        .disabled(name.isEmpty || target.isEmpty)
                }
            }
        }
    }
}
