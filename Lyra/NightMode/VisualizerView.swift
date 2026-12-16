import SwiftUI

/// The night-mode visualizer, in ten switchable styles (Settings →
/// "Visualizer style"). Every style is driven by the same live spectrum
/// (`audio.bands`) and beat pulse, follows the animation mode
/// (Music Sync / Default / Idle / None) and animation speed, and is
/// coloured by the visualizer colour mode (Mono / Album / Gradient /
/// Rainbow).
struct VisualizerView: View {

    @ObservedObject var audio: AudioLevelMonitor
    @ObservedObject var settings: SettingsStore
    /// Album colours for the Album/Gradient colour modes.
    var accent: Color = .white
    var accent2: Color = .white
    var accent3: Color = .white

    var body: some View {
        switch settings.visualizerStyle {
        case .radial:
            RadialVisualizerView(audio: audio, settings: settings, accent: accent, accent2: accent2, accent3: accent3)
        case .bars:
            BarsVisualizerView(audio: audio, settings: settings, accent: accent, accent2: accent2, accent3: accent3)
        case .wave:
            WaveVisualizerView(audio: audio, settings: settings, accent: accent, accent2: accent2, accent3: accent3)
        case .circle:
            CircleVisualizerView(audio: audio, settings: settings, accent: accent, accent2: accent2, accent3: accent3)
        case .particles:
            ParticlesVisualizerView(audio: audio, settings: settings, accent: accent, accent2: accent2, accent3: accent3)
        case .mirrorBars:
            MirrorBarsVisualizerView(audio: audio, settings: settings, accent: accent, accent2: accent2, accent3: accent3)
        case .spectrumRing:
            SpectrumRingVisualizerView(audio: audio, settings: settings, accent: accent, accent2: accent2, accent3: accent3)
        case .aurora:
            AuroraVisualizerView(audio: audio, settings: settings, accent: accent, accent2: accent2, accent3: accent3)
        case .starfield:
            StarfieldVisualizerView(audio: audio, settings: settings, accent: accent, accent2: accent2, accent3: accent3)
        case .vuArcs:
            VUArcsVisualizerView(audio: audio, settings: settings, accent: accent, accent2: accent2, accent3: accent3)
        }
    }
}

/// Shared level computation: one band's height (0...1) for the current
/// animation mode, with the speed setting applied to idle motion.
enum VisualizerLevel {

    static func level(
        band: Float,
        index: Int,
        now: Double,
        audio: AudioLevelMonitor,
        settings: SettingsStore
    ) -> CGFloat {
        let mode: AnimationMode = audio.isActive ? settings.animationMode : .idle
        let t = now * settings.animationSpeed.timeScale
        switch mode {
        case .none:
            return 0.05
        case .idle:
            return 0.10 + 0.08 * CGFloat(sin(t * 1.6 + Double(index) * 0.35))
        case .musicSync:
            return CGFloat(band) * (1 + CGFloat(audio.beatPulse) * 0.6)
        case .default:
            return CGFloat(band)
        }
    }

    /// Average level of a slice of the spectrum (for ribbons and meters).
    static func averageLevel(
        bands: [Float],
        range: Range<Int>,
        now: Double,
        audio: AudioLevelMonitor,
        settings: SettingsStore
    ) -> CGFloat {
        guard !bands.isEmpty else { return 0 }
        let slice = range.clamped(to: 0 ..< bands.count)
        guard !slice.isEmpty else { return 0 }
        let sum = slice.reduce(Float(0)) { $0 + bands[$1] }
        return level(band: sum / Float(slice.count), index: slice.lowerBound, now: now, audio: audio, settings: settings)
    }
}

/// Colour resolution for every visualizer, per the colour-mode setting.
enum VisualizerPalette {

    static func color(
        mode: VisualizerColorMode,
        index: Int,
        count: Int,
        level: CGFloat,
        now: Double,
        accent: Color,
        accent2: Color,
        accent3: Color
    ) -> Color {
        let fraction = count > 1 ? Double(index) / Double(count - 1) : 0
        switch mode {
        case .mono:
            return .white.opacity(0.3 + 0.7 * min(1, max(0, level)))
        case .album:
            return mix(accent, accent2, accent3, at: fraction).opacity(0.45 + 0.55 * min(1, max(0, level)))
        case .gradient:
            // Colour travels with intensity: quiet = accent2, loud = accent.
            return mix(accent2, accent, accent3, at: Double(min(1, max(0, level)))).opacity(0.5 + 0.5 * min(1, max(0, level)))
        case .rainbow:
            let hue = (fraction + now * 0.03).truncatingRemainder(dividingBy: 1.0)
            return Color(hue: hue, saturation: 0.75, brightness: 1.0).opacity(0.4 + 0.6 * min(1, max(0, level)))
        }
    }

    /// Three-stop colour mix (0 → a, 0.5 → b, 1 → c).
    static func mix(_ a: Color, _ b: Color, _ c: Color, at t: Double) -> Color {
        let t = min(1, max(0, t))
        if t < 0.5 { return blend(a, b, t * 2) }
        return blend(b, c, (t - 0.5) * 2)
    }

    static func blend(_ a: Color, _ b: Color, _ t: Double) -> Color {
        let ca = NSColor(a).usingColorSpace(.sRGB) ?? .white
        let cb = NSColor(b).usingColorSpace(.sRGB) ?? .white
        var ar: CGFloat = 0, ag: CGFloat = 0, ab: CGFloat = 0, aa: CGFloat = 0
        var br: CGFloat = 0, bg: CGFloat = 0, bb: CGFloat = 0, ba: CGFloat = 0
        ca.getRed(&ar, green: &ag, blue: &ab, alpha: &aa)
        cb.getRed(&br, green: &bg, blue: &bb, alpha: &ba)
        let f = CGFloat(min(1, max(0, t)))
        return Color(
            red: Double(ar + (br - ar) * f),
            green: Double(ag + (bg - ag) * f),
            blue: Double(ab + (bb - ab) * f)
        )
    }
}

/// Falling peak caps shared by the bar visualizers (audioMotion-style
/// peak hold). Held in a class so Canvas redraws can decay peaks by
/// elapsed time without mutating SwiftUI state mid-render.
final class PeakStore {
    private(set) var peaks: [CGFloat] = []
    private var lastUpdate: Double = 0

    func update(levels: [CGFloat], now: Double) -> [CGFloat] {
        if peaks.count != levels.count {
            peaks = levels
            lastUpdate = now
            return peaks
        }
        let elapsed = max(0, now - lastUpdate)
        lastUpdate = now
        let decay = CGFloat(elapsed) * 0.55
        for i in levels.indices {
            peaks[i] = max(levels[i], peaks[i] - decay)
        }
        return peaks
    }
}

/// Bottom spectrum bars: a row of vertical bars whose heights follow the
/// music, with a bright cap and a falling peak marker on each bar.
struct BarsVisualizerView: View {

    @ObservedObject var audio: AudioLevelMonitor
    @ObservedObject var settings: SettingsStore
    var accent: Color = .white
    var accent2: Color = .white
    var accent3: Color = .white

    private let barCount = 48
    @State private var peakStore = PeakStore()

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let now = timeline.date.timeIntervalSinceReferenceDate
                let gap: CGFloat = 4
                let barWidth = (size.width - gap * CGFloat(barCount - 1)) / CGFloat(barCount)
                var levels: [CGFloat] = []
                for i in 0 ..< barCount {
                    let band = audio.bands[i % max(1, audio.bands.count)]
                    levels.append(min(1, max(0, VisualizerLevel.level(
                        band: band, index: i, now: now, audio: audio, settings: settings
                    ))))
                }
                let peaks = peakStore.update(levels: levels, now: now)
                for i in 0 ..< barCount {
                    let level = levels[i]
                    let height = max(4, level * size.height * 0.85)
                    let x = CGFloat(i) * (barWidth + gap)
                    let rect = CGRect(x: x, y: size.height - height, width: barWidth, height: height)
                    let color = VisualizerPalette.color(
                        mode: settings.visualizerColorMode, index: i, count: barCount,
                        level: level, now: now, accent: accent, accent2: accent2, accent3: accent3
                    )
                    context.fill(Path(roundedRect: rect, cornerRadius: barWidth / 2), with: .color(color))
                    // Falling peak marker.
                    let peakY = size.height - max(4, peaks[i] * size.height * 0.85)
                    let peak = CGRect(x: x, y: peakY - 2, width: barWidth, height: 3)
                    context.fill(Path(roundedRect: peak, cornerRadius: 1.5), with: .color(.white.opacity(0.9)))
                }
            }
        }
    }
}

/// Mirror bars: the spectrum mirrored around a centre line, like a
/// reflection on still water, with peak markers on both sides.
struct MirrorBarsVisualizerView: View {

    @ObservedObject var audio: AudioLevelMonitor
    @ObservedObject var settings: SettingsStore
    var accent: Color = .white
    var accent2: Color = .white
    var accent3: Color = .white

    private let barCount = 48
    @State private var peakStore = PeakStore()

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let now = timeline.date.timeIntervalSinceReferenceDate
                let gap: CGFloat = 4
                let barWidth = (size.width - gap * CGFloat(barCount - 1)) / CGFloat(barCount)
                let centerY = size.height / 2
                var levels: [CGFloat] = []
                for i in 0 ..< barCount {
                    let band = audio.bands[i % max(1, audio.bands.count)]
                    levels.append(min(1, max(0, VisualizerLevel.level(
                        band: band, index: i, now: now, audio: audio, settings: settings
                    ))))
                }
                let peaks = peakStore.update(levels: levels, now: now)
                for i in 0 ..< barCount {
                    let level = levels[i]
                    let half = max(2, level * size.height * 0.42)
                    let x = CGFloat(i) * (barWidth + gap)
                    let color = VisualizerPalette.color(
                        mode: settings.visualizerColorMode, index: i, count: barCount,
                        level: level, now: now, accent: accent, accent2: accent2, accent3: accent3
                    )
                    let top = CGRect(x: x, y: centerY - half, width: barWidth, height: half)
                    let bottom = CGRect(x: x, y: centerY, width: barWidth, height: half)
                    context.fill(Path(roundedRect: top, cornerRadius: barWidth / 2), with: .color(color))
                    context.fill(Path(roundedRect: bottom, cornerRadius: barWidth / 2), with: .color(color.opacity(0.55)))
                    // Peak markers.
                    let peakHalf = max(2, peaks[i] * size.height * 0.42)
                    let peakTop = CGRect(x: x, y: centerY - peakHalf - 2, width: barWidth, height: 2.5)
                    let peakBottom = CGRect(x: x, y: centerY + peakHalf, width: barWidth, height: 2.5)
                    context.fill(Path(roundedRect: peakTop, cornerRadius: 1.25), with: .color(.white.opacity(0.9)))
                    context.fill(Path(roundedRect: peakBottom, cornerRadius: 1.25), with: .color(.white.opacity(0.5)))
                }
                // Centre line.
                var mid = Path()
                mid.move(to: CGPoint(x: 0, y: centerY))
                mid.addLine(to: CGPoint(x: size.width, y: centerY))
                context.stroke(mid, with: .color(.white.opacity(0.18)), lineWidth: 1)
            }
        }
    }
}

/// A flowing waveform: the spectrum drawn as a smooth line across the
/// view, mirrored above and below a centre line, drifting with time.
struct WaveVisualizerView: View {

    @ObservedObject var audio: AudioLevelMonitor
    @ObservedObject var settings: SettingsStore
    var accent: Color = .white
    var accent2: Color = .white
    var accent3: Color = .white

    private let pointCount = 64

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let now = timeline.date.timeIntervalSinceReferenceDate
                let t = now * settings.animationSpeed.timeScale
                let centerY = size.height / 2
                let amplitude = size.height * 0.32
                var top = Path()
                var bottom = Path()
                for i in 0 ... pointCount {
                    let fraction = CGFloat(i) / CGFloat(pointCount)
                    let bandIndex = Int(fraction * CGFloat(max(1, audio.bands.count - 1)))
                    let band = audio.bands[bandIndex % max(1, audio.bands.count)]
                    let level = VisualizerLevel.level(
                        band: band, index: bandIndex, now: now, audio: audio, settings: settings
                    )
                    // Gentle travelling ripple on top of the spectrum.
                    let ripple = 0.12 * CGFloat(sin(t * 2.2 + Double(i) * 0.4))
                    let offset = max(0, level) * amplitude + ripple * amplitude
                    let x = fraction * size.width
                    if i == 0 {
                        top.move(to: CGPoint(x: x, y: centerY - offset))
                        bottom.move(to: CGPoint(x: x, y: centerY + offset))
                    } else {
                        top.addLine(to: CGPoint(x: x, y: centerY - offset))
                        bottom.addLine(to: CGPoint(x: x, y: centerY + offset))
                    }
                }
                let lineColor = VisualizerPalette.color(
                    mode: settings.visualizerColorMode, index: 0, count: 2,
                    level: 0.9, now: now, accent: accent, accent2: accent2, accent3: accent3
                )
                let lineColor2 = VisualizerPalette.color(
                    mode: settings.visualizerColorMode, index: 1, count: 2,
                    level: 0.9, now: now, accent: accent, accent2: accent2, accent3: accent3
                )
                // Fill between the two lines with a soft wash.
                var area = Path()
                area.addPath(top)
                area.addLine(to: CGPoint(x: size.width, y: centerY))
                area.addLine(to: CGPoint(x: 0, y: centerY))
                area.closeSubpath()
                context.fill(area, with: .color(lineColor.opacity(0.12)))
                context.stroke(
                    top,
                    with: .linearGradient(
                        Gradient(colors: [lineColor, lineColor2]),
                        startPoint: CGPoint(x: 0, y: centerY),
                        endPoint: CGPoint(x: size.width, y: centerY)
                    ),
                    lineWidth: 2
                )
                context.stroke(bottom, with: .color(lineColor2.opacity(0.85)), lineWidth: 2)
                // Centre line.
                var mid = Path()
                mid.move(to: CGPoint(x: 0, y: centerY))
                mid.addLine(to: CGPoint(x: size.width, y: centerY))
                context.stroke(mid, with: .color(.white.opacity(0.15)), lineWidth: 1)
            }
        }
    }
}

/// A full 360° circle of bars radiating outward, pulsing with the beat.
struct CircleVisualizerView: View {

    @ObservedObject var audio: AudioLevelMonitor
    @ObservedObject var settings: SettingsStore
    var accent: Color = .white
    var accent2: Color = .white
    var accent3: Color = .white

    private let barCount = 72

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let now = timeline.date.timeIntervalSinceReferenceDate
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let radius = min(size.width, size.height) * 0.28
                for i in 0 ..< barCount {
                    let band = audio.bands[i % max(1, audio.bands.count)]
                    let level = VisualizerLevel.level(
                        band: band, index: i, now: now, audio: audio, settings: settings
                    )
                    let angle = (CGFloat(i) / CGFloat(barCount)) * 2 * .pi - .pi / 2
                    let inner = radius
                    let outer = radius + 6 + max(0, level) * radius * 0.7
                    let p1 = CGPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner)
                    let p2 = CGPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer)
                    var path = Path()
                    path.move(to: p1)
                    path.addLine(to: p2)
                    let color = VisualizerPalette.color(
                        mode: settings.visualizerColorMode, index: i, count: barCount,
                        level: level, now: now, accent: accent, accent2: accent2, accent3: accent3
                    )
                    context.stroke(path, with: .color(color), lineWidth: 2)
                }
                // Base circle.
                let circleRect = CGRect(
                    x: center.x - radius, y: center.y - radius,
                    width: radius * 2, height: radius * 2
                )
                context.stroke(
                    Path(ellipseIn: circleRect),
                    with: .color(.white.opacity(0.12)),
                    lineWidth: 1
                )
            }
        }
    }
}

/// Spectrum ring: the spectrum as a smooth filled ring that swells and
/// breathes with the music, with peak dots riding the crest.
struct SpectrumRingVisualizerView: View {

    @ObservedObject var audio: AudioLevelMonitor
    @ObservedObject var settings: SettingsStore
    var accent: Color = .white
    var accent2: Color = .white
    var accent3: Color = .white

    private let pointCount = 96
    @State private var peakStore = PeakStore()

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let now = timeline.date.timeIntervalSinceReferenceDate
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let baseRadius = min(size.width, size.height) * 0.24
                let maxReach = min(size.width, size.height) * 0.24

                var levels: [CGFloat] = []
                for i in 0 ..< pointCount {
                    let bandIndex = Int(Double(i) / Double(pointCount) * Double(max(1, audio.bands.count)))
                    let band = audio.bands[bandIndex % max(1, audio.bands.count)]
                    levels.append(min(1, max(0, VisualizerLevel.level(
                        band: band, index: bandIndex, now: now, audio: audio, settings: settings
                    ))))
                }
                // Light smoothing so the ring flows instead of jittering.
                var smooth: [CGFloat] = []
                for i in 0 ..< pointCount {
                    let prev = levels[(i + pointCount - 1) % pointCount]
                    let next = levels[(i + 1) % pointCount]
                    smooth.append((prev + levels[i] * 2 + next) / 4)
                }
                let peaks = peakStore.update(levels: smooth, now: now)

                func point(_ i: Int, _ level: CGFloat) -> CGPoint {
                    let angle = (CGFloat(i) / CGFloat(pointCount)) * 2 * .pi - .pi / 2
                    let r = baseRadius + level * maxReach
                    return CGPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r)
                }

                // Filled ring body.
                var ring = Path()
                for i in 0 ..< pointCount {
                    let p = point(i, smooth[i])
                    if i == 0 { ring.move(to: p) } else { ring.addLine(to: p) }
                }
                ring.closeSubpath()
                let fillColor = VisualizerPalette.color(
                    mode: settings.visualizerColorMode, index: 0, count: 2,
                    level: 0.7, now: now, accent: accent, accent2: accent2, accent3: accent3
                )
                let fillColor2 = VisualizerPalette.color(
                    mode: settings.visualizerColorMode, index: 1, count: 2,
                    level: 0.7, now: now, accent: accent, accent2: accent2, accent3: accent3
                )
                context.fill(
                    ring,
                    with: .linearGradient(
                        Gradient(colors: [fillColor.opacity(0.30), fillColor2.opacity(0.18)]),
                        startPoint: CGPoint(x: center.x, y: center.y - baseRadius * 2),
                        endPoint: CGPoint(x: center.x, y: center.y + baseRadius * 2)
                    )
                )
                context.stroke(ring, with: .color(fillColor.opacity(0.95)), lineWidth: 2)

                // Peak dots.
                for i in 0 ..< pointCount {
                    let p = point(i, peaks[i])
                    let dot = Path(ellipseIn: CGRect(x: p.x - 1.6, y: p.y - 1.6, width: 3.2, height: 3.2))
                    context.fill(dot, with: .color(.white.opacity(0.85)))
                }

                // Inner glow breathing with the beat.
                let glowRadius = baseRadius * (0.55 + 0.25 * CGFloat(audio.beatPulse))
                let glowRect = CGRect(
                    x: center.x - glowRadius, y: center.y - glowRadius,
                    width: glowRadius * 2, height: glowRadius * 2
                )
                context.fill(
                    Path(ellipseIn: glowRect),
                    with: .radialGradient(
                        Gradient(colors: [fillColor.opacity(0.35), fillColor.opacity(0)]),
                        center: center, startRadius: 0, endRadius: glowRadius
                    )
                )
            }
        }
    }
}

/// Aurora: three layered ribbons of light drifting across the view,
/// their swell driven by the low, mid and high spectrum.
struct AuroraVisualizerView: View {

    @ObservedObject var audio: AudioLevelMonitor
    @ObservedObject var settings: SettingsStore
    var accent: Color = .white
    var accent2: Color = .white
    var accent3: Color = .white

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let now = timeline.date.timeIntervalSinceReferenceDate
                let t = now * settings.animationSpeed.timeScale
                let bands = audio.bands
                let lows = VisualizerLevel.averageLevel(bands: bands, range: 0 ..< 12, now: now, audio: audio, settings: settings)
                let mids = VisualizerLevel.averageLevel(bands: bands, range: 12 ..< 30, now: now, audio: audio, settings: settings)
                let highs = VisualizerLevel.averageLevel(bands: bands, range: 30 ..< 48, now: now, audio: audio, settings: settings)

                let ribbons: [(level: CGFloat, phase: Double, speed: Double, yBase: CGFloat, colorIndex: Int)] = [
                    (lows, 0.0, 0.35, 0.42, 0),
                    (mids, 2.1, 0.55, 0.55, 1),
                    (highs, 4.2, 0.8, 0.68, 2),
                ]
                for ribbon in ribbons {
                    let color = VisualizerPalette.color(
                        mode: settings.visualizerColorMode, index: ribbon.colorIndex, count: 3,
                        level: ribbon.level, now: now, accent: accent, accent2: accent2, accent3: accent3
                    )
                    let amplitude = size.height * (0.05 + 0.16 * min(1, max(0, ribbon.level)))
                    var path = Path()
                    let steps = 48
                    for i in 0 ... steps {
                        let x = size.width * CGFloat(i) / CGFloat(steps)
                        let wave = sin(t * ribbon.speed + Double(i) * 0.28 + ribbon.phase)
                            + 0.5 * sin(t * ribbon.speed * 1.7 + Double(i) * 0.11 + ribbon.phase * 2)
                        let y = size.height * ribbon.yBase + CGFloat(wave) * amplitude
                        if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                        else { path.addLine(to: CGPoint(x: x, y: y)) }
                    }
                    // Ribbon body: stroke down to the bottom with a fade.
                    var body = path
                    body.addLine(to: CGPoint(x: size.width, y: size.height))
                    body.addLine(to: CGPoint(x: 0, y: size.height))
                    body.closeSubpath()
                    context.fill(
                        body,
                        with: .linearGradient(
                            Gradient(colors: [color.opacity(0.34), color.opacity(0)]),
                            startPoint: CGPoint(x: 0, y: size.height * ribbon.yBase - amplitude),
                            endPoint: CGPoint(x: 0, y: size.height)
                        )
                    )
                    context.stroke(path, with: .color(color.opacity(0.85)), lineWidth: 2)
                }
            }
        }
    }
}

/// Starfield: a sky of twinkling stars whose brightness follows the
/// music; strong beats launch a shooting star.
struct StarfieldVisualizerView: View {

    @ObservedObject var audio: AudioLevelMonitor
    @ObservedObject var settings: SettingsStore
    var accent: Color = .white
    var accent2: Color = .white
    var accent3: Color = .white

    private let starCount = 130

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let now = timeline.date.timeIntervalSinceReferenceDate
                let t = now * settings.animationSpeed.timeScale
                for i in 0 ..< starCount {
                    // Deterministic star positions (golden-ratio scatter).
                    let fx = (Double(i) * 0.6180339887).truncatingRemainder(dividingBy: 1.0)
                    let fy = (Double(i) * 0.7548776662).truncatingRemainder(dividingBy: 1.0)
                    let x = CGFloat(fx) * size.width
                    let y = CGFloat(fy) * size.height
                    let band = audio.bands[i % max(1, audio.bands.count)]
                    let level = VisualizerLevel.level(
                        band: band, index: i, now: now, audio: audio, settings: settings
                    )
                    let twinkle = 0.5 + 0.5 * sin(t * (1.2 + fx * 2.4) + Double(i) * 1.7)
                    let brightness = 0.25 + 0.75 * min(1, max(0, level)) * CGFloat(twinkle)
                    let radius: CGFloat = 0.8 + 2.2 * min(1, max(0, level)) * CGFloat(twinkle)
                    let color = VisualizerPalette.color(
                        mode: settings.visualizerColorMode, index: i, count: starCount,
                        level: brightness, now: now, accent: accent, accent2: accent2, accent3: accent3
                    )
                    let star = Path(ellipseIn: CGRect(
                        x: x - radius, y: y - radius, width: radius * 2, height: radius * 2
                    ))
                    context.fill(star, with: .color(color))
                    // Cross sparkle on the brightest stars.
                    if brightness > 0.75 {
                        var cross = Path()
                        let arm = radius * 3.2
                        cross.move(to: CGPoint(x: x - arm, y: y))
                        cross.addLine(to: CGPoint(x: x + arm, y: y))
                        cross.move(to: CGPoint(x: x, y: y - arm))
                        cross.addLine(to: CGPoint(x: x, y: y + arm))
                        context.stroke(cross, with: .color(color.opacity(0.5)), lineWidth: 0.8)
                    }
                }

                // Shooting star: appears in the 1.2 s after each strong beat
                // (beat bucket derived from time so it stays deterministic).
                if audio.beatPulse > 0.55 {
                    let bucket = Int(now * 2)
                    let sx = CGFloat((Double(bucket) * 0.381966).truncatingRemainder(dividingBy: 1.0)) * size.width * 0.7 + size.width * 0.15
                    let sy = size.height * 0.18
                    let progress = CGFloat(audio.beatPulse)
                    let head = CGPoint(x: sx + progress * 120, y: sy + progress * 60)
                    let tail = CGPoint(x: head.x - 90 * progress, y: head.y - 45 * progress)
                    var streak = Path()
                    streak.move(to: tail)
                    streak.addLine(to: head)
                    context.stroke(
                        streak,
                        with: .linearGradient(
                            Gradient(colors: [.white.opacity(0), .white.opacity(0.9)]),
                            startPoint: tail, endPoint: head
                        ),
                        lineWidth: 2
                    )
                    let headDot = Path(ellipseIn: CGRect(x: head.x - 2.5, y: head.y - 2.5, width: 5, height: 5))
                    context.fill(headDot, with: .color(.white))
                }
            }
        }
    }
}

/// VU arcs: two analog-style meters — bass on the left, treble on the
/// right — with needles, tick marks and peak-hold arcs.
struct VUArcsVisualizerView: View {

    @ObservedObject var audio: AudioLevelMonitor
    @ObservedObject var settings: SettingsStore
    var accent: Color = .white
    var accent2: Color = .white
    var accent3: Color = .white

    @State private var peakStore = PeakStore()

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let now = timeline.date.timeIntervalSinceReferenceDate
                let bass = VisualizerLevel.averageLevel(bands: audio.bands, range: 0 ..< 16, now: now, audio: audio, settings: settings)
                let treble = VisualizerLevel.averageLevel(bands: audio.bands, range: 24 ..< 48, now: now, audio: audio, settings: settings)
                let levels = [min(1, max(0, bass)), min(1, max(0, treble))]
                let peaks = peakStore.update(levels: levels, now: now)

                let meters: [(center: CGPoint, level: CGFloat, peak: CGFloat, label: String, colorIndex: Int)] = [
                    (CGPoint(x: size.width * 0.27, y: size.height * 0.62), levels[0], peaks[0], "BASS", 0),
                    (CGPoint(x: size.width * 0.73, y: size.height * 0.62), levels[1], peaks[1], "TREBLE", 1),
                ]
                let radius = min(size.width, size.height) * 0.30
                for meter in meters {
                    drawMeter(
                        context: context, center: meter.center, radius: radius,
                        level: meter.level, peak: meter.peak, label: meter.label,
                        color: VisualizerPalette.color(
                            mode: settings.visualizerColorMode, index: meter.colorIndex, count: 2,
                            level: meter.level, now: now, accent: accent, accent2: accent2, accent3: accent3
                        )
                    )
                }
            }
        }
    }

    private func drawMeter(
        context: GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        level: CGFloat,
        peak: CGFloat,
        label: String,
        color: Color
    ) {
        // Arc spans 240°..-60° (i.e. 210°..-30° in canvas terms).
        let startAngle = 150.0 * .pi / 180
        let sweep = 240.0 * .pi / 180
        func angle(for value: CGFloat) -> CGFloat {
            CGFloat(startAngle + Double(value) * sweep)
        }
        func point(at value: CGFloat, radius r: CGFloat) -> CGPoint {
            let a = angle(for: value)
            return CGPoint(x: center.x + cos(a) * r, y: center.y + sin(a) * r)
        }

        // Track arc.
        var track = Path()
        track.addArc(center: center, radius: radius, startAngle: Angle(radians: startAngle), endAngle: Angle(radians: startAngle + sweep), clockwise: false)
        context.stroke(track, with: .color(.white.opacity(0.14)), lineWidth: 5)

        // Level arc.
        var levelArc = Path()
        levelArc.addArc(center: center, radius: radius, startAngle: Angle(radians: startAngle), endAngle: Angle(radians: startAngle + Double(level) * sweep), clockwise: false)
        context.stroke(levelArc, with: .color(color), lineWidth: 5)

        // Ticks.
        for tick in 0 ... 10 {
            let v = CGFloat(tick) / 10
            let p1 = point(at: v, radius: radius - 10)
            let p2 = point(at: v, radius: radius - (tick % 5 == 0 ? 22 : 16))
            var tickPath = Path()
            tickPath.move(to: p1)
            tickPath.addLine(to: p2)
            context.stroke(tickPath, with: .color(.white.opacity(tick % 5 == 0 ? 0.55 : 0.3)), lineWidth: 1.4)
        }

        // Peak marker.
        let peakPoint = point(at: peak, radius: radius)
        let peakDot = Path(ellipseIn: CGRect(x: peakPoint.x - 3.5, y: peakPoint.y - 3.5, width: 7, height: 7))
        context.fill(peakDot, with: .color(.white))

        // Needle.
        var needle = Path()
        needle.move(to: center)
        needle.addLine(to: point(at: level, radius: radius - 14))
        context.stroke(needle, with: .color(.white.opacity(0.95)), lineWidth: 2.4)
        let hub = Path(ellipseIn: CGRect(x: center.x - 5, y: center.y - 5, width: 10, height: 10))
        context.fill(hub, with: .color(.white))

        // Label + value.
        context.draw(
            Text(label).font(.system(size: 11, weight: .bold, design: .rounded)).foregroundColor(.white.opacity(0.6)),
            at: CGPoint(x: center.x, y: center.y + radius * 0.42), anchor: .center
        )
        context.draw(
            Text("\(Int(level * 100))").font(.system(size: 17, weight: .semibold, design: .rounded)).foregroundColor(.white),
            at: CGPoint(x: center.x, y: center.y + radius * 0.62), anchor: .center
        )
    }
}

/// Floating glowing particles: each one orbits slowly and grows/brights
/// with its own spectrum band and the beat pulse.
struct ParticlesVisualizerView: View {

    @ObservedObject var audio: AudioLevelMonitor
    @ObservedObject var settings: SettingsStore
    var accent: Color = .white
    var accent2: Color = .white
    var accent3: Color = .white

    private let particleCount = 64

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let now = timeline.date.timeIntervalSinceReferenceDate
                let t = now * settings.animationSpeed.timeScale
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let maxRadius = min(size.width, size.height) * 0.42
                for i in 0 ..< particleCount {
                    // Deterministic per-particle seed: stable layout, no jumping.
                    let seed = Double(i * 2654435761 % 1000) / 1000.0
                    let angle = seed * 2 * .pi + t * 0.12 * (seed > 0.5 ? 1 : -1)
                    let orbit = 0.25 + 0.65 * seed
                    let band = audio.bands[i % max(1, audio.bands.count)]
                    let level = VisualizerLevel.level(
                        band: band, index: i, now: now, audio: audio, settings: settings
                    )
                    let radius = maxRadius * CGFloat(orbit) * (1 + 0.15 * CGFloat(audio.beatPulse))
                    let point = CGPoint(
                        x: center.x + cos(angle) * radius,
                        y: center.y + sin(angle) * radius * 0.85
                    )
                    let size: CGFloat = 2 + 7 * min(1, max(0, level))
                    let color = VisualizerPalette.color(
                        mode: settings.visualizerColorMode, index: i, count: particleCount,
                        level: level, now: now, accent: accent, accent2: accent2, accent3: accent3
                    )
                    let circle = Path(ellipseIn: CGRect(
                        x: point.x - size / 2, y: point.y - size / 2,
                        width: size, height: size
                    ))
                    context.fill(circle, with: .color(color))
                    // Soft halo on the loudest particles.
                    if level > 0.55 {
                        let halo = Path(ellipseIn: CGRect(
                            x: point.x - size, y: point.y - size,
                            width: size * 2, height: size * 2
                        ))
                        context.fill(halo, with: .color(color.opacity(0.14)))
                    }
                }
            }
        }
    }
}
