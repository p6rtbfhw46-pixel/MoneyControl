import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct SpendWiseV2BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct V2BackupRestoreScreen: View {
    @Environment(\.modelContext) private var modelContext
    @State private var document = SpendWiseV2BackupDocument()
    @State private var isExporting = false
    @State private var isImporting = false
    @State private var notice: String?
    @State private var detectedBackupKind: SpendWiseBackupKind?

    var body: some View {
        NavigationStack {
            List {
                Section("Dados V2") {
                    Button("Exportar backup V2") {
                        do {
                            document = SpendWiseV2BackupDocument(data: try SpendWiseV2BackupService(context: modelContext).exportData())
                            isExporting = true
                        } catch {
                            notice = String(describing: error)
                        }
                    }
                    Button("Restaurar backup") {
                        isImporting = true
                    }
                }
                Section {
                    Text("O fluxo normal usa apenas o store V2. O restore aceita backups V1 e V2; um backup V1 é convertido para V2 antes de substituir os dados.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Backup e restore")
            .fileExporter(
                isPresented: $isExporting,
                document: document,
                contentType: .json,
                defaultFilename: "spendwise-v2-backup.json"
            ) { result in
                if case .failure(let error) = result { notice = String(describing: error) }
            }
            .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
                do {
                    let url = try result.get()
                    let data = try Data(contentsOf: url)
                    let service = SpendWiseV2BackupService(context: modelContext)
                    let kind = try service.detectBackupKind(data)
                    try service.importData(data)
                    detectedBackupKind = kind
                    notice = kind == .v1Legacy
                        ? "Backup V1 convertido e restaurado no store V2. Reabra a conta corrente para atualizar os dados."
                        : "Backup V2 restaurado. Reabra a conta corrente para atualizar os dados."
                } catch {
                    notice = "Não foi possível restaurar este backup: \(error)"
                }
            }
            .alert("Backup", isPresented: Binding(
                get: { notice != nil },
                set: { if !$0 { notice = nil } }
            )) {
                Button("OK") { notice = nil }
            } message: {
                Text(notice ?? "")
            }
        }
    }
}
