import SwiftUI

/// The night-mode visualizer, in five switchable styles (Settings →
/// "Visualizer style"). Every style is driven by the same live spectrum
/// (`audio.bands`) and beat pulse, and follows the animation mode
/// (Music Sync / Default / Idle / None) and animation speed.
struct VisualizerView: View {

    @ObservedObject var audio: AudioLevelMonitor
    @ObservedObject var settings: SettingsStore

    var body: some View {
        switch settings.visualizerStyle {
        case .radial:
            RadialVisualizerView(audio: audio, settings: settings)
        case .bars:
            BarsVisualizerView(audio: audio, settings: settings)
        case .wave:
            WaveVisualizerView(audio: audio, settings: settings)
        case .circle:
            CircleVisualizerView(audio: audio, settings: settings)
        case .particles:
            ParticlesVisualizerView(audio: audio, settings: settings)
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
}

/// Bottom spectrum bars: a row of vertical bars whose heights follow the
/// music, with a bright cap on each bar.
struct BarsVisualizerView: View {

    @ObservedObject var audio: AudioLevelMonitor
    @ObservedObject var settings: SettingsStore

    private let barCount = 48

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let now = timeline.date.timeIntervalSinceReferenceDate
                let gap: CGFloat = 4
                let barWidth = (size.width - gap * CGFloat(barCount - 1)) / CGFloat(barCount)
                for i in 0 ..< barCount {
                    let band = audio.bands[i % max(1, audio.bands.count)]
                    let level = VisualizerLevel.level(
                        band: band, index: i, now: now, audio: audio, settings: settings
                    )
                    let height = max(4, min(1, max(0, level)) * size.height * 0.85)
                    let x = CGFloat(i) * (barWidth + gap)
                    let rect = CGRect(x: x, y: size.height - height, width: barWidth, height: height)
                    let alpha = 0.3 + 0.7 * min(1, max(0, level))
                    context.fill(
                        Path(roundedRect: rect, cornerRadius: barWidth / 2),
                        with: .color(.white.opacity(alpha))
                    )
                    // Bright cap.
                    let cap = CGRect(x: x, y: size.height - height, width: barWidth, height: 3)
                    context.fill(Path(roundedRect: cap, cornerRadius: 1.5), with: .color(.white))
                }
            }
        }
    }
}

/// A flowing waveform: the spectrum drawn as a smooth line across the
/// view, mirrored above and below a centre line, drifting with time.
struct WaveVisualizerView: View {

    @ObservedObject var audio: AudioLevelMonitor
    @ObservedObject var settings: SettingsStore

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
                // Fill between the two lines with a soft gradient of white.
                var area = Path()
                area.addPath(top)
                area.addLine(to: CGPoint(x: size.width, y: centerY))
                area.addLine(to: CGPoint(x: 0, y: centerY))
                area.closeSubpath()
                context.fill(area, with: .color(.white.opacity(0.10)))
                context.stroke(top, with: .color(.white.opacity(0.9)), lineWidth: 2)
                context.stroke(bottom, with: .color(.white.opacity(0.9)), lineWidth: 2)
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
                    let alpha = 0.25 + 0.75 * min(1, max(0, level))
                    context.stroke(path, with: .color(.white.opacity(alpha)), lineWidth: 2)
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

/// Floating glowing particles: each one orbits slowly and grows/brights
/// with its own spectrum band and the beat pulse.
struct ParticlesVisualizerView: View {

    @ObservedObject var audio: AudioLevelMonitor
    @ObservedObject var settings: SettingsStore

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
                    let alpha = 0.25 + 0.75 * min(1, max(0, level))
                    let circle = Path(ellipseIn: CGRect(
                        x: point.x - size / 2, y: point.y - size / 2,
                        width: size, height: size
                    ))
                    context.fill(circle, with: .color(.white.opacity(alpha)))
                    // Soft halo on the loudest particles.
                    if level > 0.55 {
                        let halo = Path(ellipseIn: CGRect(
                            x: point.x - size, y: point.y - size,
                            width: size * 2, height: size * 2
                        ))
                        context.fill(halo, with: .color(.white.opacity(0.12)))
                    }
                }
            }
        }
    }
}
