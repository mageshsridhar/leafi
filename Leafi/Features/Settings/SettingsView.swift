import SwiftUI

/// Settings (ST-1, ST-2, PL-1, PL-2, SEC-3).
struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var hasKeys = false
    @State private var editingKeys = false
    @State private var checking = false
    @State private var exporting = false
    @State private var restoring = false
    /// False when shown as a tab rather than a sheet.
    var showsDone = true

    var body: some View {
        @Bindable var settings = app.settings
        NavigationStack {
            Form {
                Section("Security") {
                    Toggle("Require Face ID", isOn: $settings.requireFaceID).tint(Theme.positive)
                }
                Section("Sync") {
                    LabeledContent("Last synced", value: SettingsText.lastSynced(app.lastSynced))
                    Toggle("Background refresh", isOn: $settings.backgroundRefresh).tint(Theme.positive)
                    Button {
                        checking = true
                        Task { await app.checkBanksNow(); checking = false }
                    } label: {
                        HStack { Text("Check banks for new transactions"); Spacer(); if checking { ProgressView() } }
                    }
                    .disabled(checking || !hasKeys)
                }
                Section {
                    Picker("Mode", selection: Binding(get: { app.settings.environment }, set: { try? app.switchEnvironment(to: $0); Task { await reloadKeys() } })) {
                        ForEach(PlaidEnvironment.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    LabeledContent("Connections", value: "\(app.settings.connectionsUsed(in: app.settings.environment)) of \(AppSettings.connectionLimit)")
                    Button { editingKeys = true } label: {
                        LabeledContent("API keys", value: hasKeys ? "Saved in Keychain" : "Not set")
                    }
                    .tint(.primary)
                } header: { Text("Plaid") } footer: {
                    Text("Sandbox uses Plaid's test banks. Live uses your real accounts. Each mode keeps its own data.")
                }
                Section("Data") {
                    Button("Export encrypted backup") { exporting = true }
                    Button("Restore from backup") { restoring = true }
                }
                Section {
                    Picker("Theme", selection: $settings.theme) {
                        ForEach(AppTheme.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    Toggle("Colorblind-safe chart colors", isOn: $settings.accessibleCharts).tint(Theme.positive)
                } header: { Text("Appearance") } footer: {
                    Text("Uses a high-contrast palette tuned for red-green color blindness across Analytics charts.")
                }
                Section {
                    Toggle("Smart alerts", isOn: Binding(
                        get: { app.settings.smartAlerts },
                        set: { enabled in
                            if enabled {
                                Task {
                                    let granted = await LocalAlerts.requestPermission()
                                    app.settings.smartAlerts = granted
                                }
                            } else {
                                app.settings.smartAlerts = false
                            }
                        }
                    ))
                    .tint(Theme.positive)
                } header: { Text("Notifications") } footer: {
                    Text("On-device alerts after sync for bill price increases, upcoming bills due tomorrow, and unusually large charges.")
                }
            }
            .tint(Theme.accent)
            .navigationTitle("Settings")
            .toolbar { if showsDone { Button("Done") { dismiss() } } }
            .task { await reloadKeys() }
            .sheet(isPresented: $exporting) { ExportBackupSheet() }
            .sheet(isPresented: $restoring) { RestoreBackupSheet() }
            .sheet(isPresented: $editingKeys, onDismiss: { Task { await reloadKeys() } }) {
                KeysSheet(environment: app.settings.environment).presentationDetents([.medium])
            }
        }
    }

    private func reloadKeys() async { hasKeys = await app.hasKeys() }
}

/// Enter Plaid keys for the current mode (PL-1). Values are never shown again after saving.
struct KeysSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let environment: PlaidEnvironment
    @State private var clientID = ""
    @State private var secret = ""
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    // One-time-code content types stop iOS offering to save these in the Passwords app (iCloud).
                    TextField("client_id", text: $clientID).textInputAutocapitalization(.never).autocorrectionDisabled()
                        .textContentType(.oneTimeCode)
                    SecureField("secret", text: $secret).textContentType(.oneTimeCode).privacySensitive()
                } footer: {
                    Text("From dashboard.plaid.com → Developers → Keys. Use the \(environment == .sandbox ? "Sandbox" : "Production") secret. Saved only in this phone's Keychain.")
                }
                if let error { Text(error).foregroundStyle(Theme.negative) }
            }
            .navigationTitle("\(environment.label) keys").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let credentials = KeysForm.credentials(clientID: clientID, secret: secret) else { return }
                        Task {
                            do { try await app.saveKeys(credentials); dismiss() } catch { self.error = "Couldn't save to the Keychain." }
                        }
                    }
                    .disabled(KeysForm.credentials(clientID: clientID, secret: secret) == nil)
                }
            }
        }
    }
}
