import Foundation
import Observation
import SwiftData

/// V2 read model for the current-account screen.
/// It consumes only the selected period, its persisted summary, and referenced balances.
@MainActor
@Observable
final class CurrentAccountV2ViewModel {
    private let repository: CurrentAccountV2Repository

    private(set) var periodKey: Int?
    private(set) var snapshot: CurrentAccountV2Snapshot?
    private(set) var isLoading = false
    private(set) var lastError: Error?

    init(context: ModelContext) {
        self.repository = CurrentAccountV2Repository(context: context)
    }

    func reload(
        periodKey: Int,
        transactionLimit: Int = 200,
        transactionOffset: Int = 0
    ) {
        isLoading = true
        lastError = nil

        do {
            snapshot = try repository.load(
                periodKey: periodKey,
                transactionLimit: transactionLimit,
                transactionOffset: transactionOffset
            )
            self.periodKey = periodKey
        } catch {
            snapshot = nil
            lastError = error
        }

        isLoading = false
    }
}
