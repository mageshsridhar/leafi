import SwiftUI

enum ConnectionMeter {
    static func segments(used: Int, limit: Int = AppSettings.connectionLimit) -> [Bool] { (0..<limit).map { $0 < used } }
}

enum AddAccountText {
    static func message(for outcome: LinkOutcome) -> String? {
        outcome == .cancelled ? "No account was added." : nil
    }

    static func message(for error: Error) -> String {
        if let error = error as? LinkError, error == .connectionLimitReached { return "You've used all 10 connections on Plaid's Trial plan." }
        if let error = error as? LinkError, error == .storeUnavailable { return "Unlock your phone, then try again. Nothing was changed." }
        if let error = error as? PlaidError, error.code == "INVALID_API_KEYS" { return "Plaid didn't accept the API keys. Check them in Settings." }
        if error is URLError { return "Couldn't reach Plaid. Check your connection and try again." }
        // Anything else from Plaid is usually a setup issue in the Plaid Dashboard: say what Plaid said.
        if let error = error as? PlaidError { return "Plaid couldn't start linking: \(error.message) (\(error.code))" }
        let ns = error as NSError
        return "Something went wrong. Nothing was changed. (\(ns.domain) \(ns.code))"
    }
}

/// AA-1 to AA-3.
struct AddAccountSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var working = false
    @State private var message: String?
    @State private var hasKeys = true

    var body: some View {
        let used = app.settings.connectionsUsed(in: app.settings.environment)
        let canAdd = app.settings.canAddConnection(in: app.settings.environment)
        VStack(spacing: 14) {
            Image(systemName: "building.columns").font(.title).frame(width: 56, height: 56)
                .foregroundStyle(Theme.background).background(Color.primary, in: RoundedRectangle(cornerRadius: 16))
            Text("Link a bank account").font(.title2.bold())
            Text("You'll sign in to your bank on Plaid's secure page. Your bank password never touches this app.")
                .font(.subheadline).foregroundStyle(Theme.secondaryText).multilineTextAlignment(.center)
            VStack(alignment: .leading, spacing: 8) {
                HStack { Text("Connections").font(.footnote.weight(.semibold)); Spacer(); Text("\(used) of \(AppSettings.connectionLimit) used").font(.footnote).foregroundStyle(Theme.secondaryText) }
                HStack(spacing: 3) {
                    ForEach(Array(ConnectionMeter.segments(used: used).enumerated()), id: \.offset) { _, filled in
                        Capsule().fill(filled ? Color.primary : Color.primary.opacity(0.12)).frame(height: 6)
                    }
                }
                Text("Each bank login uses one. Removing a bank doesn't give the slot back.").font(.caption).foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14).background(Theme.background, in: RoundedRectangle(cornerRadius: 14))
            if let message { Text(message).font(.footnote).foregroundStyle(Theme.negative).multilineTextAlignment(.center) }
            if !hasKeys { Text("Add your Plaid API keys in Settings first.").font(.footnote).foregroundStyle(Theme.negative) }
            Button { Task { await link() } } label: {
                HStack { if working { ProgressView().tint(Theme.background) }; Text(working ? "Linking…" : "Continue to Plaid") }
                    .font(.body.weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 15)
                    .foregroundStyle(Theme.background).background(Color.primary, in: RoundedRectangle(cornerRadius: 14))
            }
            .disabled(!canAdd || working || !hasKeys)
            .opacity(canAdd && hasKeys ? 1 : 0.4)
            Button("Cancel") { dismiss() }.foregroundStyle(Theme.secondaryText)
        }
        .padding(22)
        .presentationBackground(Theme.surface)
        .task { hasKeys = await app.hasKeys() }
    }

    private func link() async {
        // Never link into temporary storage: the bank would be lost and still use a connection.
        if app.isUsingFallbackStore, !app.reopenRealStoreIfNeeded() { message = AddAccountText.message(for: LinkError.storeUnavailable); return }
        guard let plaid = await app.plaidClient() else { hasKeys = false; return }
        working = true
        defer { working = false }
        let service = LinkService(context: app.context, plaid: plaid, secrets: app.secrets, settings: app.settings, web: WebAuthenticator())
        do {
            let outcome = try await service.addAccount()
            if let text = AddAccountText.message(for: outcome) { message = text; return }
            dismiss()
            await app.refresh(forceRecurring: true) // AA-2: first sync for the new card(s)
        } catch {
            message = AddAccountText.message(for: error)
        }
    }
}
