#if DEBUG
import SwiftData
import SwiftUI

struct PerformanceStartupShellView: View {
    var body: some View {
        VStack(spacing: 12) {
            Text("Performance startup probe")
                .font(.headline)
            Text("Shell ready")
                .accessibilityIdentifier("performanceStartupProbeResult")
        }
        .padding()
    }
}

struct PerformanceStartupTransactionsProbeView: View {
    @Query private var transactions: [MoneyTransaction]

    var body: some View {
        VStack(spacing: 12) {
            Text("Performance startup probe")
                .font(.headline)
            Text("Transactions: \(transactions.count)")
                .accessibilityIdentifier("performanceStartupProbeResult")
        }
        .padding()
    }
}

struct PerformanceStartupAllQueriesProbeView: View {
    @Query private var transactions: [MoneyTransaction]
    @Query private var payments: [ExpensePayment]
    @Query private var paymentHistory: [PaymentHistoryEntry]
    @Query private var exclusions: [RecurrenceExclusion]
    @Query private var creditAccounts: [CreditAccount]
    @Query private var creditMovements: [CreditMovement]
    @Query private var savingAccounts: [SavingAccount]
    @Query private var savingMovements: [SavingMovement]
    @Query private var spendAccounts: [SpendAccount]
    @Query private var accountMovements: [AccountMovement]
    @Query private var auditLogEntries: [AuditLogEntry]
    @Query private var plannings: [Planning]
    @Query private var planningItems: [PlanningItem]
    @Query private var planningMovements: [PlanningMovement]

    private var totalCount: Int {
        transactions.count + payments.count + paymentHistory.count + exclusions.count
            + creditAccounts.count + creditMovements.count + savingAccounts.count
            + savingMovements.count + spendAccounts.count + accountMovements.count
            + auditLogEntries.count + plannings.count + planningItems.count
            + planningMovements.count
    }

    var body: some View {
        VStack(spacing: 12) {
            Text("Performance startup probe")
                .font(.headline)
            Text("All queries: \(totalCount)")
                .accessibilityIdentifier("performanceStartupProbeResult")
        }
        .padding()
    }
}

struct PerformanceTestDataView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var isWorking = false
    @State private var statusMessage = ""
    @State private var showsGenerateConfirmation = false
    @State private var showsDeleteConfirmation = false
    @State private var selectedTransactionCount = 5_000

    private var hasGeneratedData: Bool {
        PerformanceTestDataGenerator.hasManifest
    }

    var body: some View {
        Form {
            Section {
                LabeledContent(
                    localized("Período", "Period"),
                    value: localized("4 anos", "4 years")
                )
                Picker(localized("Movimentos", "Movements"), selection: $selectedTransactionCount) {
                    Text("5 000").tag(5_000)
                    Text("10 000").tag(10_000)
                    Text("20 000").tag(20_000)
                }
                LabeledContent(
                    localized("Contas de teste", "Test accounts"),
                    value: "4"
                )
            } header: {
                Text(localized("Cenário", "Scenario"))
            } footer: {
                Text(localized(
                    "Os dados são gerados apenas quando confirmar. Pode demorar alguns minutos no equipamento.",
                    "Data is generated only after confirmation. It may take a few minutes on the device."
                ))
            }

            Section {
                Button {
                    showsGenerateConfirmation = true
                } label: {
                    Label(
                        localized("Gerar dados de desempenho", "Generate performance data"),
                        systemImage: "externaldrive.badge.plus"
                    )
                }
                .disabled(isWorking || hasGeneratedData)

                Button(role: .destructive) {
                    showsDeleteConfirmation = true
                } label: {
                    Label(
                        localized("Apagar apenas os dados de teste", "Delete test data only"),
                        systemImage: "trash"
                    )
                }
                .disabled(isWorking || !hasGeneratedData)
            }

            if isWorking {
                Section {
                    ProgressView()
                    Text(statusMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } else if !statusMessage.isEmpty {
                Section {
                    Text(statusMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Text(localized(
                    "Esta ferramenta existe apenas na compilação DEBUG. A limpeza utiliza os identificadores guardados no manifesto de teste e não elimina movimentos reais.",
                    "This tool exists only in DEBUG builds. Cleanup uses identifiers stored in the test manifest and does not delete real movements."
                ))
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
        }
        .navigationTitle(localized("Teste de desempenho", "Performance Test"))
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            localized(
                "Criar \(selectedTransactionCount.formatted()) movimentos?",
                "Create \(selectedTransactionCount.formatted()) movements?"
            ),
            isPresented: $showsGenerateConfirmation,
            titleVisibility: .visible
        ) {
            Button(localized("Gerar", "Generate")) {
                generate()
            }
            Button(AppStrings.text(.cancel), role: .cancel) {}
        } message: {
            Text(localized(
                "Os dados serão adicionados à base de dados deste iPhone e poderão ser removidos nesta página.",
                "The data will be added to this iPhone database and can be removed from this page."
            ))
        }
        .confirmationDialog(
            localized("Apagar os dados de teste?", "Delete test data?"),
            isPresented: $showsDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button(localized("Apagar", "Delete"), role: .destructive) {
                deleteGeneratedData()
            }
            Button(AppStrings.text(.cancel), role: .cancel) {}
        } message: {
            Text(localized(
                "Só serão eliminados os registos pertencentes ao manifesto de teste.",
                "Only records belonging to the test manifest will be deleted."
            ))
        }
    }

    private func generate() {
        isWorking = true
        statusMessage = localized("A gerar dados…", "Generating data…")
        Task { @MainActor in
            do {
                let result = try await PerformanceTestDataGenerator.generate(
                    in: modelContext.container,
                    transactionCount: selectedTransactionCount
                )
                statusMessage = localized(
                    "Concluído: \(result) registos principais criados.",
                    "Completed: \(result) main records created."
                )
            } catch {
                statusMessage = localized("Erro: \(error.localizedDescription)", "Error: \(error.localizedDescription)")
            }
            isWorking = false
        }
    }

    private func deleteGeneratedData() {
        isWorking = true
        statusMessage = localized("A remover dados de teste…", "Removing test data…")
        Task { @MainActor in
            do {
                try await PerformanceTestDataGenerator.removeGeneratedData(from: modelContext.container)
                statusMessage = localized("Dados de teste removidos.", "Test data removed.")
            } catch {
                statusMessage = localized("Erro: \(error.localizedDescription)", "Error: \(error.localizedDescription)")
            }
            isWorking = false
        }
    }

    private func localized(_ portuguese: String, _ english: String) -> String {
        AppStrings.currentLanguage == .portuguese ? portuguese : english
    }
}

enum PerformanceTestDataGenerator {
    private struct Manifest: Codable {
        let transactionIDs: [UUID]
        let accountIDs: [UUID]
    }

    private static let manifestKey = "debug.performanceTestData.manifest.v1"
    private static let accountCount = 4

    static var hasManifest: Bool {
        UserDefaults.standard.data(forKey: manifestKey) != nil
    }

    static func generate(in container: ModelContainer, transactionCount: Int) async throws -> Int {
        guard !hasManifest else { return 0 }
        let context = ModelContext(container)
        context.autosaveEnabled = false

        let calendar = Calendar.current
        let currentMonth = calendar.date(
            from: calendar.dateComponents([.year, .month], from: Date())
        ) ?? Date()
        let firstMonth = calendar.date(byAdding: .month, value: -47, to: currentMonth) ?? currentMonth

        let accountNames = ["[TESTE] Conta principal", "[TESTE] Conta despesas", "[TESTE] Conta digital", "[TESTE] Conta partilhada"]
        let accountBalances = [4_500.0, 1_800.0, 950.0, 2_250.0]
        var accountIDs: [UUID] = []

        for index in 0..<accountCount {
            let account = SpendAccount(
                name: accountNames[index],
                iconName: "wallet.pass.fill",
                colorName: ["blue", "orange", "green", "purple"][index],
                initialBalance: accountBalances[index],
                createdAt: firstMonth
            )
            context.insert(account)
            accountIDs.append(account.id)
        }
        try storeManifest(transactionIDs: [], accountIDs: accountIDs)

        let expenseNames = [
            "Supermercado", "Eletricidade", "Água", "Internet", "Combustível",
            "Restaurante", "Farmácia", "Seguro", "Subscrição", "Lazer",
            "Roupa", "Transportes", "Casa", "Educação", "Saúde"
        ]
        let incomeNames = ["Ordenado", "Reembolso", "Trabalho extra", "Prémio"]
        let categories = [
            ExpenseCategory.needs.rawValue,
            ExpenseCategory.wants.rawValue,
            ExpenseCategory.savingsAndDebt.rawValue
        ]

        var transactionIDs: [UUID] = []
        transactionIDs.reserveCapacity(transactionCount)

        for index in 0..<transactionCount {
            let monthOffset = index % 48
            let month = calendar.date(byAdding: .month, value: monthOffset, to: firstMonth) ?? firstMonth
            let isIncome = index % 5 == 0
            let accountID = accountIDs[index % accountIDs.count]
            let day = (index * 7 % 27) + 1
            let amount: Double
            let title: String

            if isIncome {
                amount = 350 + Double((index * 37) % 2_400)
                title = "[TESTE] " + incomeNames[index % incomeNames.count]
            } else {
                amount = 5 + Double((index * 29) % 480)
                title = "[TESTE] " + expenseNames[index % expenseNames.count]
            }

            let transaction = MoneyTransaction(
                title: title,
                day: day,
                monthStart: month,
                amount: amount,
                kind: isIncome ? TransactionKind.income.rawValue : TransactionKind.expense.rawValue,
                isPaid: true,
                expenseCategory: isIncome ? nil : categories[index % categories.count],
                expenseName: isIncome ? nil : title,
                incomeDescription: isIncome ? title : nil,
                accountID: accountID
            )
            context.insert(transaction)
            transactionIDs.append(transaction.id)

            let transactionDate = calendar.date(byAdding: .day, value: day - 1, to: month) ?? month
            if !isIncome {
                let paidAmount = index % 11 == 0 ? amount * 0.6 : amount
                context.insert(ExpensePayment(
                    transactionID: transaction.id,
                    monthStart: month,
                    amountPaid: paidAmount
                ))
                let history = PaymentHistoryEntry(
                    transactionID: transaction.id,
                    monthStart: month,
                    amount: paidAmount,
                    paidAt: transactionDate,
                    note: "[TESTE]",
                    accountID: accountID
                )
                context.insert(history)
                context.insert(AccountMovement(
                    accountID: accountID,
                    transactionID: transaction.id,
                    paymentHistoryID: history.id,
                    date: transactionDate,
                    type: AccountMovementKind.expensePayment.rawValue,
                    amount: paidAmount,
                    note: "[TESTE] Pagamento"
                ))
            } else {
                context.insert(AccountMovement(
                    accountID: accountID,
                    transactionID: transaction.id,
                    date: transactionDate,
                    type: AccountMovementKind.income.rawValue,
                    amount: amount,
                    note: "[TESTE] Rendimento"
                ))
            }

            if index > 0 && index % 2_000 == 0 {
                try storeManifest(transactionIDs: transactionIDs, accountIDs: accountIDs)
                try context.save()
                await Task.yield()
            }
        }

        try storeManifest(transactionIDs: transactionIDs, accountIDs: accountIDs)
        try context.save()
        return transactionIDs.count
    }

    private static func storeManifest(transactionIDs: [UUID], accountIDs: [UUID]) throws {
        let manifest = Manifest(transactionIDs: transactionIDs, accountIDs: accountIDs)
        UserDefaults.standard.set(try JSONEncoder().encode(manifest), forKey: manifestKey)
    }

    static func removeGeneratedData(from container: ModelContainer) async throws {
        guard let data = UserDefaults.standard.data(forKey: manifestKey),
              let manifest = try? JSONDecoder().decode(Manifest.self, from: data) else {
            return
        }
        let context = ModelContext(container)
        context.autosaveEnabled = false

        let transactionIDs = Set(manifest.transactionIDs)
        let accountIDs = Set(manifest.accountIDs)

        for payment in try context.fetch(FetchDescriptor<ExpensePayment>())
        where transactionIDs.contains(payment.transactionID) {
            context.delete(payment)
        }
        for history in try context.fetch(FetchDescriptor<PaymentHistoryEntry>())
        where transactionIDs.contains(history.transactionID) {
            context.delete(history)
        }
        for movement in try context.fetch(FetchDescriptor<AccountMovement>())
        where movement.transactionID.map(transactionIDs.contains) == true || accountIDs.contains(movement.accountID) {
            context.delete(movement)
        }
        for transaction in try context.fetch(FetchDescriptor<MoneyTransaction>())
        where transactionIDs.contains(transaction.id) {
            context.delete(transaction)
        }
        for account in try context.fetch(FetchDescriptor<SpendAccount>())
        where accountIDs.contains(account.id) {
            context.delete(account)
        }

        try context.save()
        UserDefaults.standard.removeObject(forKey: manifestKey)
        await Task.yield()
    }
}

struct PerformanceTestRecoveryView: View {
    @Environment(\.modelContext) private var modelContext
    let onRecovered: () -> Void

    @State private var isRemoving = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "wrench.and.screwdriver.fill")
                .font(.system(size: 44))
                .foregroundStyle(AppPalette.primary)

            Text(AppStrings.currentLanguage == .portuguese ? "Recuperação de dados de teste" : "Test Data Recovery")
                .font(.title2.bold())
                .multilineTextAlignment(.center)

            Text(AppStrings.currentLanguage == .portuguese
                ? "Este modo remove apenas os registos criados pelo teste de desempenho."
                : "This mode removes only records created by the performance test.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if isRemoving {
                ProgressView(AppStrings.currentLanguage == .portuguese ? "A remover…" : "Removing…")
            } else {
                Button {
                    removeTestData()
                } label: {
                    Text(AppStrings.currentLanguage == .portuguese ? "Remover dados de teste" : "Remove Test Data")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
        .padding(28)
    }

    private func removeTestData() {
        isRemoving = true
        errorMessage = nil
        Task { @MainActor in
            do {
                try await PerformanceTestDataGenerator.removeGeneratedData(from: modelContext.container)
                onRecovered()
            } catch {
                errorMessage = error.localizedDescription
                isRemoving = false
            }
        }
    }
}
#endif
