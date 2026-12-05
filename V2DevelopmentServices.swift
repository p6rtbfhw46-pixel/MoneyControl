import SwiftData

#if DEBUG
@MainActor
final class SpendWiseV2Services {
    let recurrence: RecurrenceGenerationServiceV2
    let payments: PaymentServiceV2
    let summaries: MonthlySummaryServiceV2
    let transfers: TransferServiceV2
    let assets: AssetMovementServiceV2
    let planning: PlanningServiceV2
    let exclusions: RecurrenceExclusionServiceV2
    let audit: AuditLogServiceV2
    let integrity: DataIntegrityServiceV2
    let currentAccount: CurrentAccountV2Repository
    let repositories: DatabaseV2RepositoryContext

    init(context: ModelContext) {
        recurrence = RecurrenceGenerationServiceV2(context: context)
        payments = PaymentServiceV2(context: context)
        summaries = MonthlySummaryServiceV2(context: context)
        transfers = TransferServiceV2(context: context)
        assets = AssetMovementServiceV2(context: context)
        planning = PlanningServiceV2(context: context)
        exclusions = RecurrenceExclusionServiceV2(context: context)
        audit = AuditLogServiceV2(context: context)
        integrity = DataIntegrityServiceV2(context: context)
        currentAccount = CurrentAccountV2Repository(context: context)
        repositories = DatabaseV2RepositoryContext(context: context)
    }
}
#endif
