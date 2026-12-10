import Foundation
import Testing
@testable import MoneyControl

struct DatabaseV2BackupMigrationReportTests {
    @Test
    func reportCapturesAllLegacyCollectionsAndDoesNotApproveIncompleteImport() throws {
        let source = SpendWiseBackup.empty
        let generatedAt = Date(timeIntervalSince1970: 1_700_000_000)

        let report = try DatabaseV2BackupMigrationReport(
            source: source,
            preservedIdentifierCount: 0,
            generatedAt: generatedAt
        )

        #expect(report.reportVersion == 1)
        #expect(report.sourceFormatVersion == SpendWiseBackup.currentVersion)
        #expect(report.sourceStructureIdentifier == SpendWiseBackup.currentStructureIdentifier)
        #expect(report.entityCounts.count == 15)
        #expect(report.entityCounts["transactions"] == 0)
        #expect(report.entityCounts["planningMovements"] == 0)
        #expect(report.sourceChecksum.count == 64)
        #expect(report.isFinanciallyEquivalent)
        #expect(!report.isSafeToImport)
    }

    @Test
    func reportRoundTripPreservesChecksumsAndFinancialDifferences() throws {
        let source = SpendWiseBackup.empty
        let report = try DatabaseV2BackupMigrationReport(
            source: source,
            targetChecksum: String(repeating: "a", count: 64),
            preservedIdentifierCount: 15,
            materializedOccurrenceCount: 13,
            roundingDifferenceCount: 1,
            financialDifferenceCount: 0,
            warnings: ["selectedCurrencyCode is outside the JSON backup"],
            generatedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(report)
        let decoded = try JSONDecoder.iso8601.decode(
            DatabaseV2BackupMigrationReport.self,
            from: data
        )

        #expect(decoded == report)
        #expect(!decoded.isFinanciallyEquivalent)
        #expect(!decoded.isSafeToImport)
        #expect(decoded.materializedOccurrenceCount == 13)
    }
}

private extension JSONDecoder {
    static var iso8601: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
