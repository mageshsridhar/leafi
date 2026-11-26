import SwiftUI

/// The Wallet's animated backdrop (light mode): a sky fading to near white, soft clouds, a leafy
/// branch across the top, and now and then a leaf that comes loose and falls.
///
/// The branch is the upper limb of the cherry-blossom artwork (`BranchArt`), dressed in dense
/// clusters of the five leaf shapes (`LeafShapes`) in five blues. Each cluster is drawn once into
/// two images (its darker leaves behind the wood, its lighter ones in front), so a frame is a few
/// dozen image draws however many leaves there are. One `TimelineView` drives everything from
/// the elapsed time: no timers, no per-leaf state, and it stops ticking when `animated` is false
/// (off screen, app in the background, Reduce Motion, or a card open over it).
struct NatureHeroBackground: View {
    var animated: Bool
    /// Screen y of the card stack's top: a falling leaf is gone once it's behind the cards, instead
    /// of drifting on down the screen. Nil (no cards) lets it fall the whole way.
    var fallFloor: CGFloat? = nil
    /// Counts only the time spent animating, so pausing freezes the scene where it is.
    @State private var clock = SceneClock()
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        // Read the safe area here (a reader that ignores it reports a zero inset), then draw edge
        // to edge in the screen's own coordinates.
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let layout = NatureLayout(size: CGSize(width: proxy.size.width + insets.leading + insets.trailing,
                                                   height: proxy.size.height + insets.top + insets.bottom),
                                      safeTop: insets.top)
            let clusters = ClusterImages.images(scale: displayScale)
            ZStack(alignment: .topLeading) {
                SkyGradientView()
                // 60 fps is plenty for slow sways and falls, and half the work of 120 on ProMotion.
                TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !animated)) { timeline in
                    let t = clock.elapsed(at: timeline.date)
                    ZStack(alignment: .topLeading) {
                        SideCloudsView(layout: layout, time: t)
                        BranchView(layout: layout, time: t, clusters: clusters)
                        FallingLeavesView(layout: layout, time: t, floor: fallFloor)
                    }
                }
            }
            .ignoresSafeArea()
        }
        .onChange(of: animated, initial: true) { _, running in clock.set(running: running, at: .now) }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The scene's own time: it only advances while the scene is animating, so a pause (scrolling,
/// a card opening, leaving the tab) holds every leaf where it is and resuming carries on from there.
@MainActor
final class SceneClock {
    private var banked: Double = 0
    private var since: Date?

    func set(running: Bool, at date: Date) {
        if running {
            if since == nil { since = date }
        } else if let since {
            banked += date.timeIntervalSince(since)
            self.since = nil
        }
    }

    func elapsed(at date: Date) -> Double {
        banked + (since.map { max(0, date.timeIntervalSince($0)) } ?? 0)
    }
}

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

// MARK: - Sky

/// 01-sky-gradient: sky blue at the top, near white by the bottom so the list stays easy to read.
struct SkyGradientView: View {
    /// The darkest point of the sky, which the leaves are measured against.
    static let topHex = "#8ECBFF"

    var body: some View {
        LinearGradient(stops: [
            .init(color: Color(hex: Self.topHex), location: 0),
            .init(color: Color(hex: "#D8EDFF"), location: 0.42),
            .init(color: Color(hex: "#F6F9FF"), location: 1),
        ], startPoint: .top, endPoint: .bottom)
    }
}

// MARK: - Clouds

/// 03-side-clouds: soft white clouds partly in view at each edge, drifting very slowly, behind
/// the branch.
struct SideCloudsView: View {
    let layout: NatureLayout
    let time: Double

    var body: some View {
        Canvas { context, size in
            let s = layout.sx
            let squash = layout.cloudSquash
            // Each cloud fades out toward its own bottom, so its flat base never shows as an edge.
            func fill(_ path: Path) {
                let box = path.boundingRect
                context.fill(path, with: .linearGradient(
                    Gradient(stops: [.init(color: .white.opacity(0.9), location: 0),
                                     .init(color: .white.opacity(0.6), location: 0.45),
                                     .init(color: Color(hex: "#EAF7FF").opacity(0), location: 1)]),
                    startPoint: CGPoint(x: 0, y: box.minY), endPoint: CGPoint(x: 0, y: box.maxY)))
            }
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
                fill(cloud.path(left))
            }
            for cloud in NatureArt.rightClouds {
                context.opacity = cloud.opacity
                fill(cloud.path(right))
            }
        }
    }
}

// MARK: - Branch

/// The wood stays still. Each leaf cluster sways a little on its own rhythm, its back half behind
/// the wood and its front half over it; the loose leaves on top sway on their own, and one that
/// has just come loose (see `FallingLeavesView`) is missing until it grows back.
struct BranchView: View {
    let layout: NatureLayout
    let time: Double
    let clusters: [ClusterImages.Pair]

    var body: some View {
        Canvas { context, _ in
            func drawClusters(front: Bool) {
                for (index, cluster) in NatureArt.clusters.enumerated() where index < clusters.count {
                    let swing = cluster.sway * sin(time * 2 * .pi / cluster.period + cluster.phase)
                    let shift = 1.0 * sin(time * 2 * .pi / (cluster.period * 1.37) + cluster.phase * 0.7)
                    var clusterContext = context
                    let anchor = layout.branchPoint(cluster.x, cluster.y)
                    clusterContext.translateBy(x: anchor.x + shift, y: anchor.y + shift * 0.4)
                    clusterContext.rotate(by: .degrees(swing))
                    clusterContext.draw(front ? clusters[index].front : clusters[index].back, at: .zero, anchor: .center)
                }
            }

            drawClusters(front: false)
            let wood = GraphicsContext.Shading.linearGradient(
                Gradient(colors: [Color(hex: "#44334F"), Color(hex: "#342A49"), Color(hex: "#57405A")]),
                startPoint: layout.branchPoint(0, 27), endPoint: layout.branchPoint(390, 297))
            context.fill(BranchArt.path.applying(layout.branchTransform), with: wood)
            drawClusters(front: true)

            for (index, loose) in NatureArt.looseLeaves.enumerated() {
                let presence = FallSchedule.presence(ofLeaf: index, at: time)
                guard presence > 0 else { continue }
                // Gentle wind: a small swing and a slight shift, each leaf on its own period and phase.
                let swing = loose.sway * sin(time * 2 * .pi / loose.period + loose.phase)
                let shift = 1.2 * sin(time * 2 * .pi / (loose.period * 1.37) + loose.phase * 0.7)
                var leafContext = context
                leafContext.opacity = presence
                let base = layout.position(of: loose)
                leafContext.translateBy(x: base.x + shift, y: base.y + shift * 0.4)
                leafContext.rotate(by: .degrees(loose.leaf.angle + swing))
                LeafArt.draw(loose.leaf, in: leafContext)
            }
        }
    }
}

/// Leaves are one of the five solid shapes in one of five blues.
enum LeafArt {
    /// Darkest to lightest. Every one is at least 3:1 against the top of the sky (the lightest,
    /// #2268C2, is 3.2:1), so leaves never melt into it.
    static let paletteHex = ["#0A2A5E", "#103A7C", "#164A98", "#1C5AB0", "#2268C2"]
    static let palette: [Color] = paletteHex.map { Color(hex: $0) }
    /// The two darkest blues sit behind the wood, the rest in front.
    static func isBack(_ color: Int) -> Bool { color < 2 }

    /// Draws a leaf pointing up from its stem at the context's origin.
    static func draw(_ leaf: NatureArt.Leaf, in context: GraphicsContext) {
        var context = context
        let size = leaf.scale * NatureLayout.leafUnit * LeafShapes.scale[leaf.shape]
        context.scaleBy(x: size, y: size)
        context.fill(LeafShapes.paths[leaf.shape], with: .color(palette[leaf.color]))
    }
}

/// Each cluster's leaves drawn once into two images (back and front), cached per display scale.
@MainActor
enum ClusterImages {
    struct Pair {
        let back: Image
        let front: Image
        /// The same pictures as bitmaps, for the Core Animation scene's layers.
        let backBitmap: CGImage?
        let frontBitmap: CGImage?
    }

    private static var cache: [CGFloat: [Pair]] = [:]
    private static var looseCache: [CGFloat: [CGImage?]] = [:]

    static func images(scale: CGFloat) -> [Pair] {
        if let cached = cache[scale] { return cached }
        let pairs = NatureArt.clusters.indices.map { index in
            let back = render(ClusterLayer(cluster: index, front: false), scale: scale)
            let front = render(ClusterLayer(cluster: index, front: true), scale: scale)
            return Pair(back: image(back, scale: scale), front: image(front, scale: scale),
                        backBitmap: back, frontBitmap: front)
        }
        cache[scale] = pairs
        return pairs
    }

    /// Each loose leaf on its own, stem at the centre, pointing up (the layer turns it).
    static func looseLeaves(scale: CGFloat) -> [CGImage?] {
        if let cached = looseCache[scale] { return cached }
        let images = NatureArt.looseLeaves.map { render(SingleLeaf(leaf: $0.leaf), scale: scale) }
        looseCache[scale] = images
        return images
    }

    private static func render(_ content: some View, scale: CGFloat) -> CGImage? {
        let renderer = ImageRenderer(content: content)
        renderer.scale = scale
        return renderer.cgImage
    }

    private static func image(_ bitmap: CGImage?, scale: CGFloat) -> Image {
        bitmap.map { Image(decorative: $0, scale: scale) } ?? Image(decorative: "")
    }
}

/// One leaf, stem at the centre of a square just big enough for it.
private struct SingleLeaf: View {
    let leaf: NatureArt.Leaf

    var body: some View {
        let extent = SingleLeaf.extent
        Canvas { context, _ in
            var leafContext = context
            leafContext.translateBy(x: extent, y: extent)
            LeafArt.draw(leaf, in: leafContext)
        }
        .frame(width: extent * 2, height: extent * 2)
    }

    static var extent: CGFloat { (61 * 0.44 * NatureLayout.leafUnit + 4).rounded(.up) }
}

/// One half of a leaf cluster, centred in a square just big enough for it.
private struct ClusterLayer: View {
    let cluster: Int
    let front: Bool

    var body: some View {
        let extent = NatureArt.clusterExtent(cluster)
        Canvas { context, _ in
            for leaf in NatureArt.clusterLeaves[cluster] where LeafArt.isBack(leaf.color) != front {
                var leafContext = context
                leafContext.translateBy(x: extent + leaf.offset.width, y: extent + leaf.offset.height)
                leafContext.rotate(by: .degrees(leaf.angle))
                LeafArt.draw(leaf, in: leafContext)
            }
        }
        .frame(width: extent * 2, height: extent * 2)
    }
}

// MARK: - Falling leaves

/// 04-falling-leaves: every so often a loose leaf on the branch comes away and drifts down the
/// screen, turning and swaying, fading as it goes. Usually one at a time, never more than two.
struct FallingLeavesView: View {
    let layout: NatureLayout
    let time: Double
    var floor: CGFloat?

    var body: some View {
        Canvas { context, size in
            for fall in FallSchedule.active(at: time) {
                let loose = NatureArt.looseLeaves[fall.leaf]
                let progress = (time - fall.start) / fall.duration
                let from = layout.position(of: loose)
                let fallHeight = size.height + 60 - from.y
                // Speeds up a little as it falls, sways side to side, drifts diagonally.
                let y = from.y + fallHeight * pow(progress, 1.15)
                let x = from.x + fall.drift * progress + fall.swayWidth * sin(progress * fall.duration * 2 * .pi / fall.swayPeriod)
                let angle = loose.leaf.angle + fall.spin * progress + 18 * sin(progress * fall.duration * 2 * .pi / fall.swayPeriod + 0.6)
                // Fades through its last stretch, so it's gone before reaching the list's lower part.
                var opacity = progress < 0.55 ? 1 : max(0, 1 - (progress - 0.55) / 0.45)
                // Past the top of the card stack it's out of sight behind the cards: gone for good
                // (faded over a short stretch, so a leaf in the margin beside the cards doesn't pop).
                if let floor {
                    opacity *= 1 - min(1, max(0, (y - floor - 10) / 30))
                }
                guard opacity > 0 else { continue }
                var leafContext = context
                leafContext.opacity = 0.9 * opacity
                leafContext.translateBy(x: x, y: y)
                leafContext.rotate(by: .degrees(angle))
                LeafArt.draw(loose.leaf, in: leafContext)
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

    /// The longest a fall can last, so `active(at:)` only looks back this far.
    static let longestFall: Double = 10

    /// Each loose leaf's own falls, in order: a frame looks up a handful instead of the whole list.
    static let fallsByLeaf: [[Fall]] = {
        var lists = Array(repeating: [Fall](), count: NatureArt.looseLeaves.count)
        for fall in falls { lists[fall.leaf].append(fall) }
        return lists
    }()

    /// How many of `list` (sorted by start) have started by `time`.
    private static func startedCount(_ list: [Fall], by time: Double) -> Int {
        var low = 0, high = list.count
        while low < high {
            let mid = (low + high) / 2
            if list[mid].start <= time { low = mid + 1 } else { high = mid }
        }
        return low
    }

    static func active(at time: Double) -> [Fall] {
        var index = startedCount(falls, by: time) - 1
        var result: [Fall] = []
        while index >= 0, falls[index].start > time - longestFall {
            if time < falls[index].start + falls[index].duration { result.append(falls[index]) }
            index -= 1
        }
        return result.reversed()
    }

    /// 1 on the branch, 0 while fallen, fading back in as it regrows.
    static func presence(ofLeaf index: Int, at time: Double) -> Double {
        let list = fallsByLeaf[index]
        let started = startedCount(list, by: time)
        guard started > 0 else { return 1 }
        let last = list[started - 1]
        let back = last.start + last.duration + regrowAfter
        return time < back ? 0 : min(1, (time - back) / regrowFade)
    }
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
            let count = Int(cluster.radius * 0.95)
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
