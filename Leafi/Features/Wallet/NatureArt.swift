import SwiftUI

/// The Wallet nature scene's shared pieces: where the artwork sits (`NatureLayout`), the sky, the
/// leaf palette, the clusters and loose leaves (`NatureArt`), their pre-rendered bitmaps
/// (`ClusterImages`) and the seeded fall schedule. `NatureHeroBackground` builds the animated
/// scene from them with Core Animation.

// MARK: - Layout

/// Where the artwork sits on this screen. The branch spans the screen's width; its height is
/// fixed (squashed a little) so the band it needs is the same on every iPhone, and the Wallet's
/// content starts just below it.
struct NatureLayout {
    let size: CGSize
    let safeTop: CGFloat

    var sx: CGFloat { size.width / 390 }
    /// Points per artwork unit, vertically.
    static let sy: CGFloat = 0.55
    /// Points per leaf unit (a leaf shape is 61 units tall).
    static let leafUnit: CGFloat = 0.8
    /// How far the Wallet's content moves down so the branch has the top of the screen to itself.
    static let contentInset: CGFloat = 146

    /// The artwork's top (y 27) sits a little under the status bar, so the highest twigs run off
    /// the top while the clock and status icons mostly stay on open sky.
    var branchTop: CGFloat { safeTop - 32 }

    func branchPoint(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: x * sx, y: branchTop + (y - 27) * Self.sy)
    }

    var branchTransform: CGAffineTransform {
        CGAffineTransform(a: sx, b: 0, c: 0, d: Self.sy, tx: 0, ty: branchTop - 27 * Self.sy)
    }

    func position(of leaf: NatureArt.LooseLeaf) -> CGPoint {
        let cluster = NatureArt.clusters[leaf.cluster]
        let anchor = branchPoint(cluster.x, cluster.y)
        return CGPoint(x: anchor.x + leaf.offset.width, y: anchor.y + leaf.offset.height)
    }

    /// The top clouds sit behind the branch; the lower ones behind the summary and cards.
    var cloudTop: CGFloat { safeTop - 30 }
    var cloudSquash: CGFloat { 0.55 }
}

// MARK: - Themes

/// The scene's colours: a daytime one for Light mode and a starry night one for Dark mode. Leaves are
/// darkest to lightest; every leaf colour clears 3:1 against the top and middle of its own sky
/// (tested), so leaves never melt into it.
struct NatureTheme: Equatable, Hashable {
    let name: String
    /// Sky gradient stops at 0, 0.42 and 1 (the last meets the page colour).
    let sky: [String]
    let leaves: [String]
    let wood: [String]
    /// Cloud colour and its opacity at the cloud's top and middle (it fades to nothing at the bottom).
    let cloud: String
    let cloudOpacity: (top: Double, middle: Double)
    let showsClouds: Bool
    let showsStars: Bool
    let showsMoon: Bool

    var leafColors: [Color] { leaves.map { Color(hex: $0) } }

    static func == (a: Self, b: Self) -> Bool { a.name == b.name }
    func hash(into hasher: inout Hasher) { hasher.combine(name) }

    static let day = NatureTheme(
        name: "day",
        sky: ["#8ECBFF", "#D8EDFF", "#F6F9FF"],
        leaves: ["#0A2A5E", "#103A7C", "#164A98", "#1C5AB0", "#2268C2"],
        wood: ["#44334F", "#342A49", "#57405A"],
        cloud: "#FFFFFF", cloudOpacity: (0.9, 0.6), showsClouds: true, showsStars: false, showsMoon: false)

    /// Night: a near-black sky with twinkling stars and a crescent moon behind the branch, moonlit
    /// blue leaves and a lighter branch; no clouds.
    static let night = NatureTheme(
        name: "night",
        sky: ["#060D22", "#0A1430", "#000000"],
        leaves: ["#3D73C2", "#4F86D4", "#679BE2", "#86B3EE", "#A8CBF6"],
        wood: ["#7A6B92", "#6A5D84", "#8A7AA0"],
        cloud: "#8FA6D6", cloudOpacity: (0, 0), showsClouds: false, showsStars: true, showsMoon: true)

    static func current(_ scheme: ColorScheme) -> NatureTheme { scheme == .dark ? night : day }
}

// MARK: - Sky

/// The sky: blue fading to near white by day, deep blue fading to black at night, so the list
/// further down stays easy to read either way.
struct SkyGradientView: View {
    let theme: NatureTheme

    var body: some View {
        LinearGradient(stops: zip(theme.sky, [0, 0.42, 1]).map { .init(color: Color(hex: $0), location: $1) },
                       startPoint: .top, endPoint: .bottom)
    }
}

/// Leaves are one of the five solid shapes in one of the theme's five colours.
enum LeafArt {
    /// The two darkest colours sit behind the wood, the rest in front.
    static func isBack(_ color: Int) -> Bool { color < 2 }

    /// Draws a leaf pointing up from its stem at the context's origin.
    static func draw(_ leaf: NatureArt.Leaf, in context: GraphicsContext, colors: [Color]) {
        var context = context
        let size = leaf.scale * NatureLayout.leafUnit * LeafShapes.scale[leaf.shape]
        context.scaleBy(x: size, y: size)
        context.fill(LeafShapes.paths[leaf.shape], with: .color(colors[leaf.color]))
    }
}

/// Each cluster's leaves drawn once into two images (back and front), retaining only the active
/// theme in memory and deduplicating loose-leaf variants.
@MainActor
enum ClusterImages {
    struct Pair {
        let back: CGImage?
        let front: CGImage?
    }

    private struct Key: Hashable { let theme: NatureTheme; let scale: CGFloat }
    private static var cachedKey: Key?
    private static var cachedPairs: [Pair]?
    private static var cachedLooseKey: Key?
    private static var cachedLoose: [CGImage?]?

    static func images(_ theme: NatureTheme, scale: CGFloat) -> [Pair] {
        let key = Key(theme: theme, scale: scale)
        if cachedKey == key, let cachedPairs { return cachedPairs }
        let colors = theme.leafColors
        let pairs = NatureArt.clusters.indices.map { index in
            Pair(back: render(ClusterLayer(cluster: index, front: false, colors: colors), scale: scale),
                 front: render(ClusterLayer(cluster: index, front: true, colors: colors), scale: scale))
        }
        cachedKey = key
        cachedPairs = pairs
        return pairs
    }

    /// Each loose leaf on its own, stem at the centre, pointing up (the layer turns it).
    static func looseLeaves(_ theme: NatureTheme, scale: CGFloat) -> [CGImage?] {
        let key = Key(theme: theme, scale: scale)
        if cachedLooseKey == key, let cachedLoose { return cachedLoose }
        let colors = theme.leafColors
        struct LeafVariant: Hashable { let shape: Int; let color: Int; let scaleBits: UInt64 }
        var byVariant: [LeafVariant: CGImage?] = [:]
        let images = NatureArt.looseLeaves.map { loose -> CGImage? in
            let leaf = loose.leaf
            let variant = LeafVariant(shape: leaf.shape, color: leaf.color, scaleBits: Double(leaf.scale).bitPattern)
            if let existing = byVariant[variant] { return existing }
            let rendered = render(SingleLeaf(leaf: leaf, colors: colors), scale: scale)
            byVariant[variant] = rendered
            return rendered
        }
        cachedLooseKey = key
        cachedLoose = images
        return images
    }

    private static func render(_ content: some View, scale: CGFloat) -> CGImage? {
        let renderer = ImageRenderer(content: content)
        renderer.scale = scale
        return renderer.cgImage
    }
}

/// One leaf, stem at the centre of a square just big enough for it.
private struct SingleLeaf: View {
    let leaf: NatureArt.Leaf
    let colors: [Color]

    var body: some View {
        let extent = SingleLeaf.extent
        Canvas { context, _ in
            var leafContext = context
            leafContext.translateBy(x: extent, y: extent)
            LeafArt.draw(leaf, in: leafContext, colors: colors)
        }
        .frame(width: extent * 2, height: extent * 2)
    }

    static var extent: CGFloat { (61 * 0.44 * NatureLayout.leafUnit + 4).rounded(.up) }
}

/// One half of a leaf cluster, centred in a square just big enough for it.
private struct ClusterLayer: View {
    let cluster: Int
    let front: Bool
    let colors: [Color]

    var body: some View {
        let extent = NatureArt.clusterExtent(cluster)
        Canvas { context, _ in
            for leaf in NatureArt.clusterLeaves[cluster] where LeafArt.isBack(leaf.color) != front {
                var leafContext = context
                leafContext.translateBy(x: extent + leaf.offset.width, y: extent + leaf.offset.height)
                leafContext.rotate(by: .degrees(leaf.angle))
                LeafArt.draw(leaf, in: leafContext, colors: colors)
            }
        }
        .frame(width: extent * 2, height: extent * 2)
    }
}

/// When leaves fall: a fixed, seeded list of falls with random gaps, speeds, sway and spin, in
/// start order (the scene turns the next few into animations as their time comes).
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
            let duration = rng.next(in: 7...longestFall)
            list.append(Fall(start: clock, duration: duration,
                             leaf: Int(rng.next(in: 0...Double(NatureArt.looseLeaves.count) - 0.001)),
                             drift: CGFloat(rng.next(in: -110...60)),
                             swayWidth: CGFloat(rng.next(in: 16...34)),
                             swayPeriod: rng.next(in: 2.4...3.6),
                             spin: rng.next(in: 1...2) * (rng.next(in: 0...1) < 0.5 ? -110 : 110)))
            clock += rng.next(in: 9...18)   // never constant, rarely two at once
        }
        return list
    }()

    /// The longest a fall can last.
    static let longestFall: Double = 10
}

/// A small, deterministic random number generator (the art looks random but is the same each run).
struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next(in range: ClosedRange<Double>) -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        let unit = Double(state >> 11) / Double(1 << 53)
        return range.lowerBound + unit * (range.upperBound - range.lowerBound)
    }
}

// MARK: - Artwork data

enum NatureArt {
    /// A leaf placed relative to its cluster's centre (offset in points).
    struct Leaf {
        let offset: CGSize
        let angle: Double
        let scale: CGFloat
        /// Which of the five leaf shapes, and which of the five blues.
        let shape: Int
        let color: Int
    }

    /// A clump of leaves at a twig tip or along a limb, in the branch artwork's units, with its
    /// own wind: swing in degrees, period in seconds, phase in radians.
    struct Cluster {
        let x: CGFloat
        let y: CGFloat
        let radius: CGFloat
        let sway: Double
        let period: Double
        let phase: Double
    }

    /// A leaf drawn on its own over a cluster, so it can sway separately and fall.
    struct LooseLeaf {
        let cluster: Int
        let leaf: Leaf
        var offset: CGSize { leaf.offset }
        let sway: Double
        let period: Double
        let phase: Double
    }

    /// Twig tips get the biggest clumps, side twigs medium ones, the limbs small ones between.
    static let clusters: [Cluster] = {
        let raw: [(CGFloat, CGFloat, CGFloat)] = [
            (161, 51, 28), (268, 30, 28), (327, 111, 28), (386, 170, 26), (379, 243, 26), (181, 239, 26), (120, 294, 24),
            (56, 211, 20), (100, 275, 20), (166, 222, 20), (155, 172, 20), (202, 108, 20), (283, 64, 20), (306, 97, 20),
            (288, 125, 18), (256, 197, 18), (288, 197, 18), (334, 145, 20), (306, 222, 18), (350, 222, 18), (338, 272, 20),
            (144, 109, 20),
            (12, 147, 16), (81, 156, 16), (137, 141, 16), (188, 150, 16), (250, 131, 16), (262, 172, 16), (325, 188, 16),
        ]
        var rng = SeededRandom(seed: 0xC1_05_7E25)
        return raw.map { x, y, radius in
            Cluster(x: x, y: y, radius: radius,
                    sway: rng.next(in: 0.8...1.8), period: rng.next(in: 3.6...6.2), phase: rng.next(in: 0...(2 * .pi)))
        }
    }()

    /// Leaves fan out from each cluster's centre in every direction, darkest drawn first.
    static let clusterLeaves: [[Leaf]] = {
        var rng = SeededRandom(seed: 0xB1_0E_1EAF)
        return clusters.map { cluster in
            // About 400 leaves in all: full, but with sky showing between the clusters.
            let count = Int(cluster.radius * 0.72)
            let spread = Double(spreadRadius(cluster))
            let leaves = (0..<count).map { _ -> Leaf in
                let direction = rng.next(in: -180...180)
                let distance = spread * rng.next(in: 0...1).squareRoot()
                let radians = direction * .pi / 180
                return Leaf(offset: CGSize(width: sin(radians) * distance, height: -cos(radians) * distance),
                            angle: direction + rng.next(in: -25...25),
                            scale: CGFloat(rng.next(in: 0.3...0.44)),
                            shape: Int(rng.next(in: 0...4.999)), color: Int(rng.next(in: 0...4.999)))
            }
            return leaves.sorted { $0.color < $1.color }
        }
    }()

    static func spreadRadius(_ cluster: Cluster) -> CGFloat { cluster.radius * 0.5 }

    /// Half the side of a cluster's image: its spread plus the longest leaf, with a little margin.
    static func clusterExtent(_ index: Int) -> CGFloat {
        (spreadRadius(clusters[index]) + 61 * 0.44 * NatureLayout.leafUnit + 4).rounded(.up)
    }

    /// One loose leaf on each of the bigger clusters, near its outer edge and in a front blue.
    static let looseLeaves: [LooseLeaf] = {
        var rng = SeededRandom(seed: 0x10_05_E1EA)
        return clusters.enumerated().compactMap { index, cluster in
            guard cluster.radius >= 18 else { return nil }
            let direction = rng.next(in: -150...150)
            let distance = Double(spreadRadius(cluster)) * rng.next(in: 0.6...1)
            let radians = direction * .pi / 180
            let leaf = Leaf(offset: CGSize(width: sin(radians) * distance, height: -cos(radians) * distance),
                            angle: direction + rng.next(in: -20...20),
                            scale: CGFloat(rng.next(in: 0.36...0.44)),
                            shape: Int(rng.next(in: 0...4.999)), color: Int(rng.next(in: 2...4.999)))
            return LooseLeaf(cluster: index, leaf: leaf,
                             sway: rng.next(in: 2.5...5.5), period: rng.next(in: 3.2...5.8), phase: rng.next(in: 0...(2 * .pi)))
        }
    }()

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
