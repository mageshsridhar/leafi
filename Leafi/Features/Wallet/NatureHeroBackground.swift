import SwiftUI
import UIKit

/// The Wallet's animated backdrop: a sky, soft clouds, a leafy branch across the top, and now and
/// then a leaf that comes loose and falls. Daytime colours in Light mode, a night look in Dark
/// mode (see `NatureTheme`).
///
/// Built from Core Animation layers rather than drawn every frame: the clouds, clusters and loose
/// leaves get repeating animations once, and each falling leaf gets one keyframe animation shortly
/// before it falls. The system's render server then moves everything and the app does next to
/// nothing per frame (measured on an iPhone: app CPU 17% → 0.1%, about 42% less CPU overall than
/// drawing it with a TimelineView and Canvas). It stops while `animated` is false (off screen, in
/// the background, Reduce Motion, a card open, or the Wallet scrolled), holding still where it is.
struct NatureHeroBackground: View {
    var animated: Bool
    var fallFloor: CGFloat? = nil
    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let theme = NatureTheme.current(colorScheme)
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let layout = NatureLayout(size: CGSize(width: proxy.size.width + insets.leading + insets.trailing,
                                                   height: proxy.size.height + insets.top + insets.bottom),
                                      safeTop: insets.top)
            ZStack(alignment: .topLeading) {
                SkyGradientView(theme: theme)
                NatureLayerScene(layout: layout, theme: theme, animated: animated, fallFloor: fallFloor, scale: displayScale)
            }
            .ignoresSafeArea()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct NatureLayerScene: UIViewRepresentable {
    let layout: NatureLayout
    let theme: NatureTheme
    let animated: Bool
    let fallFloor: CGFloat?
    let scale: CGFloat

    func makeUIView(context: Context) -> NatureLayerView { NatureLayerView() }

    func updateUIView(_ view: NatureLayerView, context: Context) {
        view.update(layout: layout, theme: theme, animated: animated, floor: fallFloor, scale: scale)
    }
}

final class NatureLayerView: UIView {
    /// Everything hangs off this layer; pausing it (speed 0) freezes the whole scene in place.
    private let scene = CALayer()
    private var built: (size: CGSize, safeTop: CGFloat, scale: CGFloat, theme: NatureTheme)?
    private var theme = NatureTheme.day
    private var layout: NatureLayout?
    private var looseLayers: [CALayer] = []
    private var looseImages: [CGImage?] = []
    private var fallLayers: [Int: CALayer] = [:]
    private var nextFall = 0
    private var floor: CGFloat?
    private var running = false
    private var timer: Timer?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        layer.addSublayer(scene)
        // Starts paused at time zero (as a Reduce Motion scene stays).
        scene.speed = 0
        scene.timeOffset = 0
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            timer?.invalidate()
            timer = nil
        } else if running && timer == nil {
            scheduleFalls()
            let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.scheduleFalls() }
            }
            RunLoop.main.add(t, forMode: .common)
            timer = t
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        scene.frame = bounds
        CATransaction.commit()
    }

    func update(layout: NatureLayout, theme: NatureTheme, animated: Bool, floor: CGFloat?, scale: CGFloat) {
        self.floor = floor
        if let built, built.size == layout.size, built.safeTop == layout.safeTop, built.scale == scale, built.theme == theme {
            // Same scene.
        } else {
            // Light/Dark switches rebuild it in the other colours; the scene's clock carries on.
            self.theme = theme
            build(layout, scale: scale)
        }
        setRunning(animated)
    }

    // MARK: Time

    /// Scene time: the scene layer's own clock, which stands still while it's paused.
    private var sceneTime: CFTimeInterval { scene.convertTime(CACurrentMediaTime(), from: nil) }

    private func setRunning(_ run: Bool) {
        guard run != running else { return }
        running = run
        if run {
            let paused = scene.timeOffset
            scene.speed = 1
            scene.timeOffset = 0
            scene.beginTime = 0
            scene.beginTime = scene.convertTime(CACurrentMediaTime(), from: nil) - paused
            scheduleFalls()
            let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.scheduleFalls() }
            }
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        } else {
            let now = sceneTime
            scene.speed = 0
            scene.timeOffset = now
            timer?.invalidate()
            timer = nil
        }
    }

    // MARK: Building

    private func build(_ layout: NatureLayout, scale: CGFloat) {
        built = (layout.size, layout.safeTop, scale, theme)
        self.layout = layout
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        scene.sublayers?.forEach { $0.removeFromSuperlayer() }
        fallLayers = [:]
        nextFall = 0
        scene.frame = CGRect(origin: .zero, size: layout.size)

        if theme.showsStars { addStars(layout) }
        if theme.showsMoon { addMoon(layout) }
        if theme.showsClouds { addClouds(layout, scale: scale) }
        let clusters = ClusterImages.images(theme, scale: scale)
        addClusters(clusters, front: false, layout: layout, scale: scale)
        addWood(layout, scale: scale)
        addClusters(clusters, front: true, layout: layout, scale: scale)
        addLooseLeaves(layout, scale: scale)
        CATransaction.commit()
    }

    /// Pre-renders each cloud into a static CGImage-backed layer so Core Animation drifts flat
    /// bitmaps without 4 continuous offscreen `CAShapeLayer` mask passes.
    private func addClouds(_ layout: NatureLayout, scale: CGFloat) {
        let s = layout.sx
        let squash = layout.cloudSquash
        let width = layout.size.width
        let tint = UIColor(Color(hex: theme.cloud))
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let cgColors = [tint.withAlphaComponent(theme.cloudOpacity.top).cgColor,
                        tint.withAlphaComponent(theme.cloudOpacity.middle).cgColor,
                        tint.withAlphaComponent(0).cgColor] as CFArray
        let locations: [CGFloat] = [0, 0.45, 1]
        guard let cgGradient = CGGradient(colorsSpace: colorSpace, colors: cgColors, locations: locations) else { return }

        let groups: [([NatureArt.Cloud], (CGFloat, CGFloat) -> CGPoint, Double, Double)] = [
            (NatureArt.leftClouds, { x, y in CGPoint(x: x * s * squash, y: layout.cloudTop + y * s) }, 40, 0),
            (NatureArt.rightClouds, { x, y in CGPoint(x: width - (390 - x) * s * squash, y: layout.cloudTop + y * s) }, 47, 1),
        ]
        for (index, (clouds, map, period, phase)) in groups.enumerated() {
            for cloud in clouds {
                let path = cloud.path(map)
                let box = path.boundingRect.integral
                guard box.width > 0 && box.height > 0 else { continue }
                let format = UIGraphicsImageRendererFormat()
                format.scale = scale
                format.opaque = false
                let bitmap = UIGraphicsImageRenderer(size: box.size, format: format).image { ctx in
                    let cg = ctx.cgContext
                    cg.addPath(path.applying(CGAffineTransform(translationX: -box.minX, y: -box.minY)).cgPath)
                    cg.clip()
                    cg.drawLinearGradient(cgGradient, start: .zero, end: CGPoint(x: 0, y: box.height), options: [])
                }.cgImage

                let layer = CALayer()
                layer.frame = box
                layer.contents = bitmap
                layer.contentsScale = scale
                layer.opacity = Float(cloud.opacity)
                // Drift: ±6 pt, left and right on their own slow rhythms (the right ones mirrored).
                let amplitude: CGFloat = index == 0 ? 6 : -6
                layer.add(sway("transform.translation.x", from: -amplitude, to: amplitude,
                               period: period, phase: phase), forKey: "drift")
                scene.addSublayer(layer)
            }
        }
    }

    /// Night (starry): small stars over the top of the screen, each twinkling on its own rhythm,
    /// showing between the leaves.
    private func addStars(_ layout: NatureLayout) {
        var rng = SeededRandom(seed: 0x57A2_5EED)
        let bottom = layout.safeTop + NatureLayout.contentInset - 10
        for _ in 0..<56 {
            let size = CGFloat(rng.next(in: 1...2.2))
            let star = CALayer()
            star.bounds = CGRect(x: 0, y: 0, width: size, height: size)
            star.cornerRadius = size / 2
            star.backgroundColor = UIColor(Color(hex: "#EAF0FF")).cgColor
            star.position = CGPoint(x: rng.next(in: 0...Double(layout.size.width)), y: rng.next(in: 0...Double(bottom)))
            let bright = rng.next(in: 0.55...0.95)
            star.opacity = Float(bright)
            star.add(sway("opacity", from: CGFloat(bright * 0.3), to: CGFloat(bright),
                          period: rng.next(in: 2.4...5.5), phase: rng.next(in: 0...(2 * .pi))), forKey: "twinkle")
            scene.addSublayer(star)
        }
    }

    /// Night (starry): a pale crescent moon with a soft glow, low on the left in the open sky under
    /// the branch and just above the summary (still behind the leaves, if one sways across it).
    private func addMoon(_ layout: NatureLayout) {
        let radius: CGFloat = 15
        let disc = CGPath(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2), transform: nil)
        let bite = CGPath(ellipseIn: CGRect(x: -radius + 7, y: -radius - 4, width: radius * 2, height: radius * 2), transform: nil)
        let moon = CAShapeLayer()
        let crescent = disc.subtracting(bite)
        moon.path = crescent
        moon.shadowPath = crescent
        moon.fillColor = UIColor(Color(hex: "#F4EBCB")).cgColor
        moon.shadowColor = moon.fillColor
        moon.shadowRadius = 10
        moon.shadowOpacity = 0.7
        moon.shadowOffset = .zero
        moon.position = CGPoint(x: 30, y: layout.safeTop + NatureLayout.contentInset - 34)
        scene.addSublayer(moon)
    }

    private func addClusters(_ images: [ClusterImages.Pair], front: Bool, layout: NatureLayout, scale: CGFloat) {
        for (index, cluster) in NatureArt.clusters.enumerated() where index < images.count {
            guard let bitmap = front ? images[index].front : images[index].back else { continue }
            let layer = CALayer()
            layer.contents = bitmap
            layer.contentsScale = scale
            layer.bounds = CGRect(x: 0, y: 0, width: CGFloat(bitmap.width) / scale, height: CGFloat(bitmap.height) / scale)
            layer.position = layout.branchPoint(cluster.x, cluster.y)
            // Its back and front halves get identical animations, so they move as one.
            let swing = cluster.sway * .pi / 180
            layer.add(sway("transform.rotation.z", from: -swing, to: swing, period: cluster.period, phase: cluster.phase), forKey: "swing")
            layer.add(sway("transform.translation.x", from: -1, to: 1, period: cluster.period * 1.37, phase: cluster.phase * 0.7), forKey: "shiftX")
            layer.add(sway("transform.translation.y", from: -0.4, to: 0.4, period: cluster.period * 1.37, phase: cluster.phase * 0.7), forKey: "shiftY")
            scene.addSublayer(layer)
        }
    }

    /// Pre-renders the branch into a tightly cropped static `CGImage` layer instead of a
    /// full-screen `CAGradientLayer` with an offscreen `CAShapeLayer` mask.
    private func addWood(_ layout: NatureLayout, scale: CGFloat) {
        let transformed = BranchArt.path.applying(layout.branchTransform)
        let box = transformed.boundingRect.integral
        guard box.width > 0 && box.height > 0 else { return }
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let cgColors = theme.wood.map { UIColor(Color(hex: $0)).cgColor } as CFArray
        guard let cgGradient = CGGradient(colorsSpace: colorSpace, colors: cgColors, locations: nil) else { return }
        let start = layout.branchPoint(0, 27)
        let end = layout.branchPoint(390, 297)

        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        let bitmap = UIGraphicsImageRenderer(size: box.size, format: format).image { ctx in
            let cg = ctx.cgContext
            cg.translateBy(x: -box.minX, y: -box.minY)
            cg.addPath(transformed.cgPath)
            cg.clip()
            cg.drawLinearGradient(cgGradient, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }.cgImage

        let layer = CALayer()
        layer.frame = box
        layer.contents = bitmap
        layer.contentsScale = scale
        scene.addSublayer(layer)
    }

    private func addLooseLeaves(_ layout: NatureLayout, scale: CGFloat) {
        looseImages = ClusterImages.looseLeaves(theme, scale: scale)
        looseLayers = NatureArt.looseLeaves.enumerated().map { index, loose in
            let layer = leafLayer(looseImages[index], scale: scale)
            layer.position = layout.position(of: loose)
            let angle = loose.leaf.angle * .pi / 180
            let swing = loose.sway * .pi / 180
            layer.add(sway("transform.rotation.z", from: angle - swing, to: angle + swing, period: loose.period, phase: loose.phase), forKey: "swing")
            layer.add(sway("transform.translation.x", from: -1.2, to: 1.2, period: loose.period * 1.37, phase: loose.phase * 0.7), forKey: "shiftX")
            layer.add(sway("transform.translation.y", from: -0.48, to: 0.48, period: loose.period * 1.37, phase: loose.phase * 0.7), forKey: "shiftY")
            scene.addSublayer(layer)
            return layer
        }
    }

    private func leafLayer(_ bitmap: CGImage?, scale: CGFloat) -> CALayer {
        let layer = CALayer()
        layer.contents = bitmap
        layer.contentsScale = scale
        let side = (bitmap.map { CGFloat($0.width) } ?? 0) / scale
        layer.bounds = CGRect(x: 0, y: 0, width: side, height: side)
        return layer
    }

    /// A gentle back-and-forth between two values, eased at both ends (close to a sine wave), started
    /// part-way through by `phase` (radians) so neighbours don't move in step.
    private func sway(_ keyPath: String, from: CGFloat, to: CGFloat, period: Double, phase: Double) -> CABasicAnimation {
        let animation = CABasicAnimation(keyPath: keyPath)
        animation.fromValue = from
        animation.toValue = to
        animation.duration = period / 2
        animation.autoreverses = true
        animation.repeatCount = .infinity
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        animation.timeOffset = period * (phase.truncatingRemainder(dividingBy: 2 * .pi) / (2 * .pi))
        animation.isRemovedOnCompletion = false
        animation.preferredFrameRateRange = Self.frameRate
        return animation
    }

    /// Same cap as the drawn scene: 60 fps is plenty for slow sways and falls (ProMotion would run 120).
    private static let frameRate = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)

    // MARK: Falling leaves

    /// Adds the falls starting in the next few seconds (and clears finished ones). Runs once a second
    /// while the scene moves; each fall is one keyframe animation the render server plays.
    private func scheduleFalls() {
        guard let layout else { return }
        let now = sceneTime
        let falls = FallSchedule.falls
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // Skip falls that are completely over (leaf already grown back).
        while nextFall < falls.count,
              falls[nextFall].start + falls[nextFall].duration + FallSchedule.regrowAfter + FallSchedule.regrowFade < now {
            nextFall += 1
        }
        while nextFall < falls.count, falls[nextFall].start < now + 4 {
            addFall(nextFall, layout: layout)
            nextFall += 1
        }
        for (index, layer) in fallLayers where falls[index].start + falls[index].duration < now {
            layer.removeFromSuperlayer()
            fallLayers[index] = nil
        }
        CATransaction.commit()
    }

    private func addFall(_ index: Int, layout: NatureLayout) {
        let fall = FallSchedule.falls[index]
        let loose = NatureArt.looseLeaves[fall.leaf]
        let scale = built?.scale ?? 3

        // The leaf on the branch: gone while it falls, growing back after.
        let away = fall.duration + FallSchedule.regrowAfter
        let presence = CAKeyframeAnimation(keyPath: "opacity")
        presence.values = [0, 0, 1]
        presence.keyTimes = [0, NSNumber(value: away / (away + FallSchedule.regrowFade)), 1]
        presence.beginTime = fall.start
        presence.duration = away + FallSchedule.regrowFade
        presence.preferredFrameRateRange = Self.frameRate
        looseLayers[fall.leaf].add(presence, forKey: "presence-\(index)")

        // The falling copy: the same path, turn and fade as the drawn scene, sampled into keyframes.
        let from = layout.position(of: loose)
        let fallHeight = layout.size.height + 60 - from.y
        let steps = 60
        var points: [NSValue] = [], angles: [CGFloat] = [], opacities: [Float] = []
        for step in 0...steps {
            let progress = Double(step) / Double(steps)
            let y = from.y + fallHeight * pow(progress, 1.15)
            let x = from.x + fall.drift * progress + fall.swayWidth * sin(progress * fall.duration * 2 * .pi / fall.swayPeriod)
            let angle = loose.leaf.angle + fall.spin * progress + 18 * sin(progress * fall.duration * 2 * .pi / fall.swayPeriod + 0.6)
            var opacity = progress < 0.55 ? 1 : max(0, 1 - (progress - 0.55) / 0.45)
            if let floor { opacity *= 1 - min(1, max(0, (y - floor - 10) / 30)) }
            points.append(NSValue(cgPoint: CGPoint(x: x, y: y)))
            angles.append(angle * .pi / 180)
            opacities.append(Float(0.9 * opacity))
        }
        let position = CAKeyframeAnimation(keyPath: "position")
        position.values = points
        let rotation = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        rotation.values = angles
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        fade.values = opacities
        let group = CAAnimationGroup()
        group.animations = [position, rotation, fade]
        group.beginTime = fall.start
        group.duration = fall.duration
        group.preferredFrameRateRange = Self.frameRate

        let layer = leafLayer(looseImages[fall.leaf], scale: scale)
        layer.position = from
        layer.opacity = 0   // only visible while its animation plays
        layer.add(group, forKey: "fall")
        scene.addSublayer(layer)
        fallLayers[index] = layer
    }
}
