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

    // Opening a card, and closing it in reverse: the other cards step aside, the card flies,
    // then the details fade in. Unhurried, eased throughout.
    static let stepAsideDuration = 0.35
    static let stepAside = Animation.easeInOut(duration: stepAsideDuration)
    static let flightDuration = 0.6
    static let flight = Animation.easeInOut(duration: flightDuration)
    static let detailsDuration = 0.3
    static let details = Animation.easeInOut(duration: detailsDuration)

    /// Keeps a removed layer drawn, unchanged, for the length of the flight. It runs on its own
    /// linear clock, so it ends with the flight rather than when SwiftUI judges the tiny change settled.
    static var holdDuringFlight: AnyTransition {
        AnyTransition.modifier(active: Hold(opacity: 0.999), identity: Hold(opacity: 1)).animation(.linear(duration: flightDuration))
    }

    struct Hold: ViewModifier {
        let opacity: Double
        func body(content: Content) -> some View { content.opacity(opacity) }
    }
}
