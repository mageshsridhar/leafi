import SwiftUI

/// The Wallet's animated backdrop (light mode): a sky fading to near white, soft clouds along both
/// edges, a blue-leafed branch across the top, and now and then a leaf that comes loose and falls.
///
/// Drawn from the `moneta_hero_svg_layers` artwork, ported to native paths so every leaf can move
/// on its own. One `TimelineView` drives everything from the elapsed time: there are no timers and
/// no per-leaf state, and it stops ticking when `animated` is false (off screen, app in the
/// background, Reduce Motion, or a card open over it).
struct NatureHeroBackground: View {
    var animated: Bool
    @State private var start = Date()

    var body: some View {
        // Read the safe area here (a reader that ignores it reports a zero inset), then draw edge
        // to edge in the screen's own coordinates.
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let layout = NatureLayout(size: CGSize(width: proxy.size.width + insets.leading + insets.trailing,
                                                   height: proxy.size.height + insets.top + insets.bottom),
                                      safeTop: insets.top)
            ZStack(alignment: .topLeading) {
                SkyGradientView()
                TimelineView(.animation(paused: !animated)) { timeline in
                    let t = animated ? timeline.date.timeIntervalSince(start) : 0
                    ZStack(alignment: .topLeading) {
                        SideCloudsView(layout: layout, time: t)
                        BranchView(layout: layout, time: t)
                        FallingLeavesView(layout: layout, time: t)
                    }
                }
            }
            .ignoresSafeArea()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Layout

/// Where the artwork sits on this screen. The SVGs were drawn on a 390 pt wide canvas; widths scale
/// with the screen, and the branch is squashed into the band above the spending summary (which
/// starts right under the status bar) so it never sits behind the numbers.
struct NatureLayout {
    let size: CGSize
    let safeTop: CGFloat

    var sx: CGFloat { size.width / 390 }
    /// Branch artwork y 0…215 maps from just above the screen top to the bottom of the status bar,
    /// so the summary's label below stays clear.
    var branchTop: CGFloat { -10 }
    var branchSY: CGFloat { (safeTop + 2) / 215 }
    /// Leaves keep their shape: a uniform scale, a little smaller than the artwork's.
    var leafScale: CGFloat { 0.62 * sx }

    func branchPoint(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: x * sx, y: branchTop + y * branchSY)
    }

    /// Clouds start below the branch and hug the edges (compressed toward their own side).
    var cloudTop: CGFloat { safeTop + 40 }
    var cloudSquash: CGFloat { 0.45 }
}

// MARK: - Sky

/// 01-sky-gradient: sky blue at the top, near white by the bottom so the list stays easy to read.
struct SkyGradientView: View {
    var body: some View {
        LinearGradient(stops: [
            .init(color: Color(hex: "#8ECBFF"), location: 0),
            .init(color: Color(hex: "#D8EDFF"), location: 0.42),
            .init(color: Color(hex: "#F6F9FF"), location: 1),
        ], startPoint: .top, endPoint: .bottom)
    }
}

// MARK: - Clouds

/// 03-side-clouds: soft white clouds partly in view at each edge, drifting very slowly.
struct SideCloudsView: View {
    let layout: NatureLayout
    let time: Double

    var body: some View {
        Canvas { context, size in
            let s = layout.sx
            let squash = layout.cloudSquash
            let shading = GraphicsContext.Shading.linearGradient(
                Gradient(stops: [.init(color: .white.opacity(0.82), location: 0), .init(color: Color(hex: "#EAF7FF").opacity(0.42), location: 1)]),
                startPoint: CGPoint(x: 0, y: layout.cloudTop), endPoint: CGPoint(x: 0, y: layout.cloudTop + 300 * s))
            // Left clouds are squashed toward the left edge, right clouds toward the right.
            let leftDrift = 6 * sin(time * 2 * .pi / 40)
            let rightDrift = -6 * sin(time * 2 * .pi / 47 + 1)
            func left(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: x * s * squash + leftDrift, y: layout.cloudTop + y * s)
            }
            func right(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: size.width - (390 - x) * s * squash + rightDrift, y: layout.cloudTop + y * s)
            }
            for cloud in NatureArt.leftClouds {
                context.opacity = cloud.opacity
                context.fill(cloud.path(left), with: shading)
            }
            for cloud in NatureArt.rightClouds {
                context.opacity = cloud.opacity
                context.fill(cloud.path(right), with: shading)
            }
        }
    }
}

// MARK: - Branch

/// 02-branch-leaves: the branch stays still; each leaf sways on its own rhythm. A leaf that has
/// just come loose (see `FallingLeavesView`) is missing from the branch until it grows back.
struct BranchView: View {
    let layout: NatureLayout
    let time: Double

    var body: some View {
        Canvas { context, _ in
            let wood = GraphicsContext.Shading.linearGradient(
                Gradient(colors: [Color(hex: "#44334F"), Color(hex: "#342A49"), Color(hex: "#57405A")]),
                startPoint: layout.branchPoint(0, 0), endPoint: layout.branchPoint(390, 215))
            for limb in NatureArt.limbs {
                var path = Path()
                path.move(to: layout.branchPoint(limb.from.x, limb.from.y))
                path.addCurve(to: layout.branchPoint(limb.to.x, limb.to.y),
                              control1: layout.branchPoint(limb.c1.x, limb.c1.y),
                              control2: layout.branchPoint(limb.c2.x, limb.c2.y))
                if let next = limb.next {
                    path.addCurve(to: layout.branchPoint(next.to.x, next.to.y),
                                  control1: layout.branchPoint(next.c1.x, next.c1.y),
                                  control2: layout.branchPoint(next.c2.x, next.c2.y))
                }
                context.stroke(path, with: wood, style: StrokeStyle(lineWidth: limb.width * layout.leafScale * 1.1, lineCap: .round, lineJoin: .round))
            }
            for (index, leaf) in NatureArt.leaves.enumerated() {
                let presence = FallSchedule.presence(ofLeaf: index, at: time)
                guard presence > 0 else { continue }
                // Gentle wind: a small swing and a slight shift, each leaf on its own period and phase.
                let swing = leaf.sway * sin(time * 2 * .pi / leaf.period + leaf.phase)
                let shift = 1.2 * sin(time * 2 * .pi / (leaf.period * 1.37) + leaf.phase * 0.7)
                var leafContext = context
                leafContext.opacity = presence
                let base = layout.branchPoint(leaf.x, leaf.y)
                leafContext.translateBy(x: base.x + shift, y: base.y + shift * 0.4)
                leafContext.rotate(by: .degrees(leaf.angle + swing))
                leafContext.scaleBy(x: leaf.scale * layout.leafScale, y: leaf.scale * layout.leafScale)
                LeafArt.draw(leaf.kind, in: leafContext)
            }
        }
    }
}

/// One leaf, drawn pointing up from its stem at the origin (in the artwork's own units).
enum LeafArt {
    enum Kind { case a, b, loose }

    static func draw(_ kind: Kind, in context: GraphicsContext) {
        let (blade, vein, colors, start, end, veinColor): (Path, Path, [Color], CGPoint, CGPoint, Color)
        switch kind {
        case .a:
            blade = Path { p in
                p.move(to: .zero)
                p.addCurve(to: CGPoint(x: 0, y: -61), control1: CGPoint(x: -19, y: -18), control2: CGPoint(x: -20, y: -43))
                p.addCurve(to: .zero, control1: CGPoint(x: 20, y: -43), control2: CGPoint(x: 19, y: -18))
            }
            vein = Path { p in p.move(to: CGPoint(x: 0, y: -2)); p.addQuadCurve(to: CGPoint(x: 0, y: -58), control: CGPoint(x: 1, y: -29)) }
            colors = [Color(hex: "#54C9F4"), Color(hex: "#168BD0"), Color(hex: "#07539B")]
            start = CGPoint(x: -20, y: -61); end = CGPoint(x: 20, y: 0)
            veinColor = Color(hex: "#B7EFFF").opacity(0.5)
        case .b:
            blade = Path { p in
                p.move(to: .zero)
                p.addCurve(to: CGPoint(x: -28, y: -51), control1: CGPoint(x: -16, y: -14), control2: CGPoint(x: -35, y: -31))
                p.addCurve(to: .zero, control1: CGPoint(x: -7, y: -52), control2: CGPoint(x: 10, y: -31))
            }
            vein = Path { p in p.move(to: CGPoint(x: 0, y: -2)); p.addQuadCurve(to: CGPoint(x: -26, y: -49), control: CGPoint(x: -10, y: -28)) }
            colors = [Color(hex: "#83E0F7"), Color(hex: "#1685C9")]
            start = CGPoint(x: -35, y: -52); end = CGPoint(x: 10, y: 0)
            veinColor = Color(hex: "#D4F7FF").opacity(0.48)
        case .loose:
            blade = Path { p in
                p.move(to: .zero)
                p.addCurve(to: CGPoint(x: 2, y: -69), control1: CGPoint(x: -23, y: -17), control2: CGPoint(x: -24, y: -48))
                p.addCurve(to: .zero, control1: CGPoint(x: 24, y: -48), control2: CGPoint(x: 19, y: -17))
            }
            vein = Path { p in p.move(to: CGPoint(x: 0, y: -2)); p.addQuadCurve(to: CGPoint(x: 2, y: -66), control: CGPoint(x: 3, y: -34)) }
            colors = [Color(hex: "#79DFF8"), Color(hex: "#168FD2"), Color(hex: "#07559C")]
            start = CGPoint(x: -24, y: -69); end = CGPoint(x: 24, y: 0)
            veinColor = Color(hex: "#D5F7FF").opacity(0.55)
        }
        context.fill(blade, with: .linearGradient(Gradient(colors: colors), startPoint: start, endPoint: end))
        context.stroke(vein, with: .color(veinColor), lineWidth: 1.2)
    }
}

// MARK: - Falling leaves

/// 04-falling-leaves: every so often a leaf on the branch comes loose and drifts down the screen,
/// turning and swaying, fading as it goes. Usually one at a time, never more than two.
struct FallingLeavesView: View {
    let layout: NatureLayout
    let time: Double

    var body: some View {
        Canvas { context, size in
            for fall in FallSchedule.active(at: time) {
                let leaf = NatureArt.leaves[fall.leaf]
                let progress = (time - fall.start) / fall.duration
                let from = layout.branchPoint(leaf.x, leaf.y)
                let fallHeight = size.height + 60 - from.y
                // Speeds up a little as it falls, sways side to side, drifts diagonally.
                let y = from.y + fallHeight * pow(progress, 1.15)
                let x = from.x + fall.drift * progress + fall.swayWidth * sin(progress * fall.duration * 2 * .pi / fall.swayPeriod)
                let angle = leaf.angle + fall.spin * progress + 18 * sin(progress * fall.duration * 2 * .pi / fall.swayPeriod + 0.6)
                // Fades through its last stretch, so it's gone before reaching the list's lower part.
                let opacity = progress < 0.55 ? 1 : max(0, 1 - (progress - 0.55) / 0.45)
                var leafContext = context
                leafContext.opacity = 0.9 * opacity
                leafContext.translateBy(x: x, y: y)
                leafContext.rotate(by: .degrees(angle))
                let scale = leaf.scale * layout.leafScale
                leafContext.scaleBy(x: scale, y: scale)
                LeafArt.draw(leaf.kind, in: leafContext)
            }
        }
    }
}

/// When leaves fall, worked out from the elapsed time alone: a fixed, seeded list of falls with
/// random gaps, speeds, sway and spin, so there's nothing to schedule or clean up.
enum FallSchedule {
    struct Fall {
        let start: Double
        let duration: Double
        let leaf: Int
        let drift: CGFloat
        let swayWidth: CGFloat
        let swayPeriod: Double
        let spin: Double
    }

    /// How long a leaf is missing from the branch after it falls, before it grows back in.
    static let regrowAfter: Double = 4
    static let regrowFade: Double = 1.5

    static let falls: [Fall] = {
        var rng = SeededRandom(seed: 0x5EED_1EAF)
        var list: [Fall] = []
        var clock = 3.5   // the first leaf goes a few seconds after the Wallet appears
        for _ in 0..<400 {
            let duration = rng.next(in: 7...10)
            list.append(Fall(start: clock, duration: duration,
                             leaf: Int(rng.next(in: 0...Double(NatureArt.leaves.count) - 0.001)),
                             drift: CGFloat(rng.next(in: -110...60)),
                             swayWidth: CGFloat(rng.next(in: 16...34)),
                             swayPeriod: rng.next(in: 2.4...3.6),
                             spin: rng.next(in: 1...2) * (rng.next(in: 0...1) < 0.5 ? -110 : 110)))
            clock += rng.next(in: 9...18)   // never constant, rarely two at once
        }
        return list
    }()

    static func active(at time: Double) -> [Fall] {
        falls.filter { time >= $0.start && time < $0.start + $0.duration }
    }

    /// 1 on the branch, 0 while fallen, fading back in as it regrows.
    static func presence(ofLeaf index: Int, at time: Double) -> Double {
        guard let last = falls.last(where: { $0.leaf == index && time >= $0.start }) else { return 1 }
        let back = last.start + last.duration + regrowAfter
        return time < back ? 0 : min(1, (time - back) / regrowFade)
    }
}

/// A small, deterministic random number generator (the falls look random but are the same each run).
struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next(in range: ClosedRange<Double>) -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        let unit = Double(state >> 11) / Double(1 << 53)
        return range.lowerBound + unit * (range.upperBound - range.lowerBound)
    }
}

// MARK: - Artwork data (from the SVG layers, in their 390 pt units)

enum NatureArt {
    struct Limb {
        struct Segment { let c1: CGPoint; let c2: CGPoint; let to: CGPoint }
        let from: CGPoint
        let c1: CGPoint
        let c2: CGPoint
        let to: CGPoint
        var next: Segment?
        let width: CGFloat
    }

    struct Leaf {
        let x: CGFloat
        let y: CGFloat
        let angle: Double
        let scale: CGFloat
        let kind: LeafArt.Kind
        /// Wind: swing in degrees, period in seconds, phase in radians.
        let sway: Double
        let period: Double
        let phase: Double
    }

    struct Cloud {
        let points: [(CGPoint, CGPoint?, CGPoint?)]   // a point, or a cubic curve (to, c1, c2)
        let opacity: Double

        func path(_ map: (CGFloat, CGFloat) -> CGPoint) -> Path {
            Path { p in
                guard let first = points.first else { return }
                p.move(to: map(first.0.x, first.0.y))
                for (to, c1, c2) in points.dropFirst() {
                    if let c1, let c2 {
                        p.addCurve(to: map(to.x, to.y), control1: map(c1.x, c1.y), control2: map(c2.x, c2.y))
                    } else {
                        p.addLine(to: map(to.x, to.y))
                    }
                }
                p.closeSubpath()
            }
        }
    }

    private static func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    static let limbs: [Limb] = [
        Limb(from: pt(-18, 190), c1: pt(70, 164), c2: pt(106, 150), to: pt(165, 132),
             next: .init(c1: pt(236, 111), c2: pt(296, 91), to: pt(410, 23)), width: 13),
        Limb(from: pt(42, 176), c1: pt(74, 140), c2: pt(86, 113), to: pt(98, 82), width: 7),
        Limb(from: pt(116, 147), c1: pt(142, 111), c2: pt(157, 84), to: pt(163, 53), width: 6),
        Limb(from: pt(202, 121), c1: pt(224, 91), c2: pt(243, 66), to: pt(251, 35), width: 7),
        Limb(from: pt(282, 94), c1: pt(303, 65), c2: pt(328, 47), to: pt(352, 20), width: 6),
        Limb(from: pt(65, 164), c1: pt(88, 182), c2: pt(111, 198), to: pt(133, 215), width: 5),
        Limb(from: pt(171, 131), c1: pt(191, 151), c2: pt(209, 171), to: pt(222, 195), width: 5),
        Limb(from: pt(265, 101), c1: pt(282, 123), c2: pt(299, 145), to: pt(307, 165), width: 5),
    ]

    /// The SVG's 17 leaves plus 8 more along the twigs for a fuller canopy (25 in all). The few
    /// that hung straight down near the summary are turned to the side.
    static let leaves: [Leaf] = {
        let raw: [(CGFloat, CGFloat, Double, CGFloat, LeafArt.Kind)] = [
            (34, 176, -53, 0.78, .a), (61, 160, 35, 0.80, .b), (96, 87, -24, 0.88, .a), (103, 82, 48, 0.75, .b),
            (137, 139, -42, 0.86, .a), (159, 62, -18, 0.86, .b), (167, 53, 29, 0.75, .a), (133, 215, 55, 0.72, .b),
            (185, 147, 62, 0.75, .a), (251, 37, -22, 0.90, .a), (251, 35, 43, 0.80, .b), (223, 193, 72, 0.75, .a),
            (309, 164, 140, 0.85, .a), (352, 21, 35, 0.86, .b), (352, 20, -25, 0.90, .a), (290, 90, -50, 0.78, .b),
            (370, 43, 55, 0.68, .a),
            (78, 128, -30, 0.70, .a), (124, 128, 30, 0.68, .b), (213, 104, -35, 0.72, .a), (232, 80, 25, 0.70, .b),
            (300, 72, -40, 0.70, .a), (318, 55, 30, 0.66, .b), (150, 98, -20, 0.66, .a), (60, 150, -60, 0.70, .b),
        ]
        var rng = SeededRandom(seed: 0xB1_0E_1EAF)
        return raw.map { x, y, angle, scale, kind in
            Leaf(x: x, y: y, angle: angle, scale: scale, kind: kind,
                 sway: rng.next(in: 2.5...5.5), period: rng.next(in: 3.2...5.8), phase: rng.next(in: 0...(2 * .pi)))
        }
    }()

    static let leftClouds: [Cloud] = [
        Cloud(points: [(pt(-35, 92), nil, nil), (pt(27, 59), pt(-32, 63), pt(0, 45)), (pt(108, 40), pt(36, 25), pt(82, 15)),
                       (pt(195, 53), pt(127, 5), pt(181, 12)), (pt(247, 108), pt(228, 53), pt(247, 78)), (pt(-35, 108), nil, nil)], opacity: 1),
        Cloud(points: [(pt(-42, 264), nil, nil), (pt(40, 230), pt(-30, 223), pt(9, 213)), (pt(139, 220), pt(58, 185), pt(113, 184)),
                       (pt(214, 264), pt(173, 202), pt(211, 225)), (pt(-42, 286), nil, nil)], opacity: 0.7),
    ]

    static let rightClouds: [Cloud] = [
        Cloud(points: [(pt(215, 118), nil, nil), (pt(281, 88), pt(222, 84), pt(254, 71)), (pt(363, 77), pt(294, 48), pt(341, 43)),
                       (pt(430, 112), pt(390, 63), pt(420, 82)), (pt(430, 143), nil, nil), (pt(215, 143), nil, nil)], opacity: 1),
        Cloud(points: [(pt(165, 314), nil, nil), (pt(244, 279), pt(174, 278), pt(211, 260)), (pt(344, 273), pt(263, 237), pt(318, 234)),
                       (pt(427, 320), pt(380, 254), pt(420, 279)), (pt(165, 340), nil, nil)], opacity: 0.78),
    ]
}
