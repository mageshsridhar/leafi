import SwiftUI

/// W-7: inline search on Wallet. The navigation bar is hidden on this screen, so the system
/// `.searchable` field never appears; this bar lives in the banner instead.
enum WalletSearch {
    static func showsCards(query: String, isSearching: Bool) -> Bool { !isSearching && query.isEmpty }

    static func resultText(count: Int) -> String {
        count == 0 ? "No matches" : count == 1 ? "1 transaction" : "\(count) transactions"
    }
}

struct WalletSearchBar: View {
    @Binding var text: String
    let onCancel: () -> Void
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.secondaryText)
                TextField("Merchant, amount or note", text: $text)
                    .focused($focused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    // The banner sets white text for its contents; the field sits on a light surface.
                    .foregroundStyle(Color(uiColor: .label))
                if !text.isEmpty {
                    Button { text = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.secondaryText) }
                        .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(Theme.surface, in: Capsule())
            Button("Cancel", action: onCancel).font(.body.weight(.medium)).foregroundStyle(Theme.accent).frame(minHeight: 44)
        }
        .task {
            // Let the header settle before the keyboard rises, so the two animations don't fight.
            try? await Task.sleep(for: .milliseconds(250))
            focused = true
        }
    }
}
