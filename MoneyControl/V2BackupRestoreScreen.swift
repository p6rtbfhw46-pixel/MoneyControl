import SwiftData
import SwiftUI
import UniformTypeIdentifiers

extension Notification.Name {
    static let spendWiseStoreDidRestore = Notification.Name("SpendWiseStoreDidRestore")
}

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
    @State private var pendingEncryptedBackup: EncryptedSpendWiseBackup?
    @State private var importPassword = ""
    @State private var showsImportPasswordPrompt = false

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
                    try handleImportedData(Data(contentsOf: url))
                } catch {
                    notice = "Não foi possível ler este backup: \(error)"
                }
            }
            .alert("Palavra-passe do backup", isPresented: $showsImportPasswordPrompt) {
                SecureField("Palavra-passe", text: $importPassword)
                Button("Cancelar", role: .cancel) {
                    pendingEncryptedBackup = nil
                    importPassword = ""
                }
                Button("Importar") {
                    decryptAndImportPendingBackup()
                }
            } message: {
                Text("Este backup V1 está protegido. Introduza a palavra-passe usada na exportação.")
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

    private func handleImportedData(_ data: Data) throws {
        let service = SpendWiseV2BackupService(context: modelContext)

        if let kind = try? service.detectBackupKind(data) {
            importData(data, kind: kind, service: service)
            return
        }

        guard let encryptedBackup = try? JSONDecoder().decode(EncryptedSpendWiseBackup.self, from: data) else {
            throw SpendWiseV2BackupError.invalidFormat
        }

        pendingEncryptedBackup = encryptedBackup
        importPassword = ""
        showsImportPasswordPrompt = true
    }

    private func decryptAndImportPendingBackup() {
        do {
            guard let pendingEncryptedBackup else {
                throw SpendWiseV2BackupError.invalidFormat
            }
            guard !importPassword.isEmpty else {
                throw BackupError.emptyPassword
            }

            let data = try pendingEncryptedBackup.decrypt(password: importPassword)
            let service = SpendWiseV2BackupService(context: modelContext)
            let kind = try service.detectBackupKind(data)
            importData(data, kind: kind, service: service)
            self.pendingEncryptedBackup = nil
            importPassword = ""
        } catch {
            notice = "Não foi possível desencriptar este backup: \(error)"
        }
    }

    private func importData(
        _ data: Data,
        kind: SpendWiseBackupKind,
        service: SpendWiseV2BackupService
    ) {
        do {
            try service.importData(data)
            NotificationCenter.default.post(name: .spendWiseStoreDidRestore, object: nil)
            detectedBackupKind = kind
            notice = kind == .v1Legacy
                ? "Backup V1 convertido e restaurado no store V2. Reabra a conta corrente para atualizar os dados."
                : "Backup V2 restaurado. Reabra a conta corrente para atualizar os dados."
        } catch {
            notice = "Não foi possível restaurar este backup: \(error)"
        }
    }
}
