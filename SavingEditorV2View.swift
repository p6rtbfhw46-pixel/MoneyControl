import SwiftUI

struct SavingEditorV2View: View {
    let accountID: UUID?

    init(accountID: UUID? = nil) { self.accountID = accountID }

    var body: some View {
        SavingEditor(request: SavingEditorRequest(savingID: accountID))
    }
}
