import SwiftUI

/// Radial audio visualizer: thin white bars radiating in an arc around a
/// circle, driven by the real-time spectrum from the audio monitor.
///
/// Animation modes (from settings):
/// - Music Sync: bars follow the spectrum, boosted on each beat.
/// - Default: bars follow the spectrum.
/// - Idle: gentle sine motion (also used when no audio tap is running).
/// - None: only a faint static ring.
struct RadialVisualizerView: View {

    @ObservedObject var audio: AudioLevelMonitor
    @ObservedObject var settings: SettingsStore
    var accent: Color = .white
    var accent2: Color = .white
    var accent3: Color = .white

    private let barCount = 90
    /// Degrees of arc covered by the bars (gap at the bottom).
    private let sweep: CGFloat = 300

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let radius = min(size.width, size.height) * 0.30
                let now = timeline.date.timeIntervalSinceReferenceDate
                let mode: AnimationMode = audio.isActive ? settings.animationMode : .idle
                let startAngle = -90 - sweep / 2

                for i in 0 ..< barCount {
                    let band = audio.bands[i % max(1, audio.bands.count)]
                    let level: CGFloat
                    switch mode {
                    case .none:
                        level = 0.05
                    case .idle:
                        level = 0.10 + 0.08 * CGFloat(sin(now * 1.6 + Double(i) * 0.35))
                    case .musicSync:
                        level = CGFloat(band) * (1 + CGFloat(audio.beatPulse) * 0.6)
                    case .default:
                        level = CGFloat(band)
                    }
                    let angle = (startAngle + sweep * CGFloat(i) / CGFloat(barCount - 1)) * .pi / 180
                    let inner = radius
                    let outer = radius + 6 + max(0, level) * radius * 0.55
                    let p1 = CGPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner)
                    let p2 = CGPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer)
                    var path = Path()
                    path.move(to: p1)
                    path.addLine(to: p2)
                    let color = VisualizerPalette.color(
                        mode: settings.visualizerColorMode, index: i, count: barCount,
                        level: level, now: now, accent: accent, accent2: accent2, accent3: accent3
                    )
                    context.stroke(path, with: .color(color), lineWidth: 1.5)
                }

                // Faint base circle the bars radiate from.
                let circleRect = CGRect(
                    x: center.x - radius,
                    y: center.y - radius,
                    width: radius * 2,
                    height: radius * 2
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
