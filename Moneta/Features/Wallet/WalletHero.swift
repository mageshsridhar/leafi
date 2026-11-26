import SwiftUI

/// Timing of the Wallet's card transitions.
enum WalletHero {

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
