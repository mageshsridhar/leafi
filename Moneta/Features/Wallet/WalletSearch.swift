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

/// The search button's matched-geometry ID, and the timing of the search and card transitions.
enum WalletHero {
    static let searchID = "search"
    static let animation = Animation.spring(duration: 0.42, bounce: 0.14)

    // Opening a card, and closing it in reverse: the other cards tuck in behind it and are
    // hidden, the card flies, then the details come in. Springs without bounce: a tap carries no
    // momentum, so overshoot would read as wobble.
    static let tuck = Animation.spring(duration: 0.25)
    static let flight = Animation.spring(duration: 0.35)
    static let details = Animation.spring(duration: 0.2)
    /// With Reduce Motion on, a card opens and closes with this crossfade and nothing moves.
    static let crossfade = Animation.easeInOut(duration: 0.2)
    /// How far the rest of the Wallet drifts (up above the card, down below it) as it fades.
    static let drift: CGFloat = 40
}
