import CryptoKit
import Foundation
@testable import MoneyControl

struct DatabaseV2BackupMigrationReport: Codable, Equatable, Sendable {
    let reportVersion: Int
    let sourceFormatVersion: Int
    let sourceStructureIdentifier: String
    let sourceChecksum: String
    let targetChecksum: String?
    let entityCounts: [String: Int]
    let preservedIdentifierCount: Int
    let materializedOccurrenceCount: Int
    let roundingDifferenceCount: Int
    let financialDifferenceCount: Int
    let warnings: [String]
    let generatedAt: Date

    init(
        source: SpendWiseBackup,
        targetChecksum: String? = nil,
        preservedIdentifierCount: Int = 0,
        materializedOccurrenceCount: Int = 0,
        roundingDifferenceCount: Int = 0,
        financialDifferenceCount: Int = 0,
        warnings: [String] = [],
        generatedAt: Date = Date()
    ) throws {
        self.reportVersion = 1
        self.sourceFormatVersion = source.version
        self.sourceStructureIdentifier = source.structureIdentifier
        self.sourceChecksum = try Self.checksum(for: source)
        self.targetChecksum = targetChecksum
        self.entityCounts = [
            "transactions": source.transactions.count,
            "payments": source.payments.count,
            "paymentHistory": source.paymentHistory.count,
            "exclusions": source.exclusions.count,
            "creditAccounts": source.creditAccounts.count,
            "creditMovements": source.creditMovements.count,
            "savingAccounts": source.savingAccounts.count,
            "savingMovements": source.savingMovements.count,
            "spendAccounts": source.spendAccounts.count,
            "accountMovements": source.accountMovements.count,
            "auditLogEntries": source.auditLogEntries.count,
            "plannings": source.plannings.count,
            "planningItemTypes": source.planningItemTypes.count,
            "planningItems": source.planningItems.count,
            "planningMovements": source.planningMovements.count
        ]
        self.preservedIdentifierCount = preservedIdentifierCount
        self.materializedOccurrenceCount = materializedOccurrenceCount
        self.roundingDifferenceCount = roundingDifferenceCount
        self.financialDifferenceCount = financialDifferenceCount
        self.warnings = warnings
        self.generatedAt = generatedAt
    }

    var isFinanciallyEquivalent: Bool {
        financialDifferenceCount == 0 && roundingDifferenceCount == 0
    }

    var isSafeToImport: Bool {
        targetChecksum != nil
            && preservedIdentifierCount > 0
            && isFinanciallyEquivalent
            && warnings.isEmpty
    }

    static func checksum(for backup: SpendWiseBackup) throws -> String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(backup)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
