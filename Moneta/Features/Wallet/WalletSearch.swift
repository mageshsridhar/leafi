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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.secondaryText)
                // The title is the field's spoken name; the prompt shows an example of what to type.
                TextField("Search transactions", text: $text, prompt: Text("Starbucks, 12.50, dinner"))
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
            // With Reduce Motion the field fades in rather than growing out of the button.
            .background {
                if reduceMotion { Capsule().fill(Theme.surface) }
                else { Capsule().fill(Theme.surface).matchedGeometryEffect(id: WalletHero.searchID, in: namespace) }
            }
            Button("Cancel", action: onCancel).font(.body.weight(.medium)).foregroundStyle(Theme.accent).frame(minHeight: 44)
        }
        // Focus at once: the keyboard rising alongside the morph is fine, waiting for it is not.
        .onAppear { focused = true }
    }
}

/// The search button's matched-geometry ID, and the timing of the search and card transitions.
enum WalletHero {
    static let searchID = "search"
    static let animation = Animation.spring(duration: 0.3)

    // Opening a card is one motion: the card flies to the card page while everything else leaves the
    // screen (above it up, below it down) and the details rise in before it lands. Closing runs it in
    // reverse. Springs without bounce: a tap carries no momentum, so overshoot would read as wobble.
    static let flight = Animation.spring(duration: 0.6)
    static let details = Animation.spring(duration: 0.45)
    /// How far into the flight the details start, so they arrive as the card settles.
    static let detailsLead = 0.2
    /// Reordering: the held card lifts, the others slide to make room, and it settles on release.
    static let lift = Animation.spring(duration: 0.25)
    static let shuffle = Animation.spring(duration: 0.3)
    static let settle = Animation.spring(duration: 0.35)
    /// A card the held one passes on its way up slips down out of sight before rising into place.
    static let dip = Animation.spring(duration: 0.2)
    /// With Reduce Motion on, a card opens and closes with this crossfade and nothing moves.
    static let crossfade = Animation.easeInOut(duration: 0.2)
}
