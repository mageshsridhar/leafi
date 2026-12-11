import SwiftUI
import UniformTypeIdentifiers

enum BackupForm {
    static let minimumLength = 8
    static let restoredMessage = "Restored. If any cards are missing, re-link them and your edits will reappear."

    static func problem(password: String, confirm: String) -> String? {
        if password.count < minimumLength { return "Use at least 8 characters." }
        if password != confirm { return "Passwords don't match." }
        return nil
    }

    static func fileName(on day: LocalDate) -> String { "Leafi Backup \(day.isoString)" }

    static func message(for error: Error) -> String {
        switch error as? BackupError {
        case .wrongPassword: "Wrong password, or the file was changed. Nothing was restored."
        case .notABackup: "That file isn't a Leafi backup."
        case .unsupportedVersion: "This backup is from a newer version of Leafi."
        case nil: "Couldn't read the file. Nothing was restored."
        }
    }
}

/// A backup file for the system "Save to Files" sheet.
struct BackupDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.data]
    let data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

/// B-1: choose a password, then save the encrypted file.
struct ExportBackupSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var confirm = ""
    @State private var working = false
    @State private var document: BackupDocument?
    @State private var exporting = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("Password", text: $password).textContentType(.oneTimeCode)
                    SecureField("Confirm password", text: $confirm).textContentType(.oneTimeCode)
                } footer: {
                    Text("You'll need this password to restore. It can't be recovered. Plaid keys and bank logins are never included.")
                }
                if let message { Text(message).foregroundStyle(Theme.secondaryText) }
            }
            .tint(Theme.accent)
            .navigationTitle("Export backup").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(working ? "Encrypting…" : "Export") { Task { await export() } }
                        .disabled(working || BackupForm.problem(password: password, confirm: confirm) != nil)
                }
            }
            .fileExporter(isPresented: $exporting, document: document, contentType: .data,
                          defaultFilename: BackupForm.fileName(on: LocalDate(.now, calendar: .current))) { result in
                if case .success = result { dismiss() } else { message = "The backup wasn't saved." }
            }
        }
    }

    private func export() async {
        working = true
        defer { working = false }
        do {
            document = BackupDocument(data: try await BackupService(context: app.context, settings: app.settings).makeBackup(password: password))
            exporting = true
        } catch {
            message = "Couldn't create the backup."
        }
    }
}

/// B-3: pick a backup file and enter its password.
struct RestoreBackupSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var file: Data?
    @State private var picking = true
    @State private var password = ""
    @State private var working = false
    @State private var message: String?
    @State private var done = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("File", value: file == nil ? "None chosen" : "Ready")
                    Button("Choose file…") { picking = true }
                    SecureField("Backup password", text: $password).textContentType(.oneTimeCode)
                } footer: {
                    Text("Restoring replaces your notes, card colors and other edits with the ones in the backup.")
                }
                if let message { Text(message).foregroundStyle(done ? Theme.positive : Theme.negative) }
            }
            .tint(Theme.accent)
            .navigationTitle("Restore backup").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(done ? "Done" : "Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if !done {
                        Button(working ? "Restoring…" : "Restore") { Task { await restore() } }
                            .disabled(working || file == nil || password.isEmpty)
                    }
                }
            }
            .fileImporter(isPresented: $picking, allowedContentTypes: [.data]) { result in
                guard case .success(let url) = result else { return }
                Task.detached {
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    let data = try? Data(contentsOf: url)
                    await MainActor.run { file = data }
                }
            }
        }
    }

    private func restore() async {
        guard let file else { return }
        working = true
        defer { working = false }
        do {
            try await BackupService(context: app.context, settings: app.settings).restore(file, password: password)
            app.didEdit()
            done = true
            message = BackupForm.restoredMessage
        } catch {
            message = BackupForm.message(for: error)
        }
    }
}
