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

/// Rubber-band and momentum spring physics for the Wallet's card stack during pull-to-refresh
/// and fast flings back to the top.
enum CardStackSpring {
    /// Maximum extra spacing added between adjacent cards (in points).
    static let maxGapStretch: CGFloat = 26
    /// Overscroll distance (pt) from rest that triggers an intentional pull-to-refresh.
    static let refreshThreshold: CGFloat = 92
    /// Overscroll distance (pt) where the pull-to-refresh progress ring begins appearing.
    static let refreshRevealStart: CGFloat = 22
    /// Upward scroll speed (pt/s) above which arriving at the top injects a momentum velocity.
    static let impactThreshold: CGFloat = 400
    /// Maximum per-gap initial velocity (pt/s) injected on a hard fling back to the top.
    static let maxImpactVelocity: CGFloat = 420

    /// Rubber-band stretch per card gap while overscrolling past the top (`pull = max(0, -offset)`).
    static func pullStretch(forOverscroll pull: CGFloat) -> CGFloat {
        guard pull > 0 else { return 0 }
        return maxGapStretch * (1 - exp(-pull / 84))
    }

    /// Per-gap velocity (pt/s) injected into the spring simulator when slamming back into the top.
    static func impactVelocity(forSpeed speed: CGFloat) -> CGFloat {
        guard speed > impactThreshold else { return 0 }
        let excess = speed - impactThreshold
        return maxImpactVelocity * (1 - exp(-excess / 1400))
    }

    /// Analytical SwiftUI `Spring` per card slot: back cards lead slightly and front cards trail,
    /// using a tight curve while pulling down and a smooth, lightly bouncy settle on release.
    static func spring(forIndex index: Int, pulling: Bool) -> Spring {
        let stagger = Double(index) * 0.032
        if pulling {
            return Spring(response: 0.18 + stagger * 0.5, dampingRatio: 0.86)
        } else {
            return Spring(response: 0.40 + stagger, dampingRatio: 0.72)
        }
    }
}
