import Foundation

enum SettingsText {
    static func lastSynced(_ date: Date?, now: Date = .now) -> String {
        guard let date else { return "Never" }
        let seconds = now.timeIntervalSince(date)
        if seconds < 60 { return "Just now" }
        if seconds < 3600 { return "\(Int(seconds / 60)) min ago" }
        if seconds < 86_400 { return "\(Int(seconds / 3600)) hr ago" }
        return "\(Int(seconds / 86_400)) d ago"
    }
}

enum KeysForm {
    static func credentials(clientID: String, secret: String) -> PlaidCredentials? {
        let id = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
        let s = secret.trimmingCharacters(in: .whitespacesAndNewlines)
        return id.isEmpty || s.isEmpty ? nil : PlaidCredentials(clientID: id, secret: s)
    }
}

extension PlaidEnvironment {
    var label: String { self == .sandbox ? "Sandbox" : "Live · Trial plan" }
}

extension AppTheme {
    var label: String { rawValue.capitalized }
}
