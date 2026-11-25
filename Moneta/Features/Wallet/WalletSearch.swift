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
    /// Shared with the Search button so the circle morphs into this field.
    let namespace: Namespace.ID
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
            .background { Capsule().fill(Theme.surface).matchedGeometryEffect(id: WalletHero.searchID, in: namespace) }
            Button("Cancel", action: onCancel).font(.body.weight(.medium)).foregroundStyle(Theme.accent).frame(minHeight: 44)
        }
        .task {
            // Let the header settle before the keyboard rises, so the two animations don't fight.
            try? await Task.sleep(for: .milliseconds(300))
            focused = true
        }
    }
}

/// IDs and timing for the Wallet's matched-geometry transitions.
enum WalletHero {
    static let searchID = "search"
    static func cardID(_ id: String) -> String { "card-\(id)" }
    static let animation = Animation.spring(duration: 0.42, bounce: 0.14)
    /// Keeps a removed layer drawn, unchanged, for the length of the flight. It runs on its own
    /// linear clock: a spring over so tiny a change counts as settled within a frame or two.
    static var holdDuringFlight: AnyTransition {
        AnyTransition.modifier(active: Hold(opacity: 0.999), identity: Hold(opacity: 1)).animation(.linear(duration: 0.45))
    }

    struct Hold: ViewModifier {
        let opacity: Double
        func body(content: Content) -> some View { content.opacity(opacity) }
    }
}
