import SwiftUI

struct CreditEditorV2View: View {
    var accountID: UUID? = nil
    var onDelete: (() -> Void)? = nil

    var body: some View {
        CreditEditor(request: CreditEditorRequest(accountID: accountID), onDelete: onDelete)
    }
}
