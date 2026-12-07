import SwiftUI

/// The glow / ambience layer of the night-mode window, in five switchable
/// effects (Settings → "Glow effect"). Every effect uses the track's
/// dominant album colours when a 2-colour gradient is selected.
struct GlowEffectView: View {

    @ObservedObject var settings: SettingsStore
    @ObservedObject var audio: AudioLevelMonitor
    /// Primary dominant album colour.
    var accent: Color = .white
    /// Secondary dominant album colour.
    var accent2: Color = .white

    var body: some View {
        if settings.edgeGlowEnabled {
            switch settings.glowEffect {
            case .edgeGlow:
                EdgeGlowView(settings: settings, accent: accent)
            case .ambience:
                AmbienceLightView(settings: settings, audio: audio, accent: accent, accent2: accent2)
            case .beatGlow:
                BeatGlowView(settings: settings, audio: audio, accent: accent)
            case .gradientFlow:
                GradientFlowView(settings: settings, accent: accent, accent2: accent2)
            case .rainbow:
                RainbowGlowView(settings: settings)
            }
        }
    }
}

/// AMBIENCE LIGHT — the room-filling glow: the whole screen is bathed in
/// soft washes of the album's dominant colours bleeding in from the
/// edges, like the light of the music itself. Clearly visible, not subtle.
struct AmbienceLightView: View {

    @ObservedObject var settings: SettingsStore
    @ObservedObject var audio: AudioLevelMonitor
    var accent: Color = .white
    var accent2: Color = .white

    var body: some View {
        TimelineView(.animation) { timeline in
            let now = timeline.date.timeIntervalSinceReferenceDate
            let t = now * settings.animationSpeed.timeScale
            // Gentle breathing: stronger on each beat in Music Sync mode.
            let mode: AnimationMode = audio.isActive ? settings.animationMode : .idle
            let breathe: CGFloat
            switch mode {
            case .musicSync:
                breathe = 0.85 + 0.30 * CGFloat(audio.beatPulse)
            case .none:
                breathe = 0.7
            default:
                breathe = 0.9 + 0.10 * CGFloat(sin(t * 0.9))
            }
            let intensity = CGFloat(settings.glowIntensity) * breathe
            GeometryReader { geometry in
                let w = geometry.size.width
                let h = geometry.size.height
                ZStack {
                    // Colour washes bleeding in from the four corners.
                    wash(color: accent, at: CGPoint(x: w * 0.08, y: h * 0.10), size: w * 0.55, intensity: intensity)
                    wash(color: accent2, at: CGPoint(x: w * 0.92, y: h * 0.12), size: w * 0.50, intensity: intensity)
                    wash(color: accent2, at: CGPoint(x: w * 0.10, y: h * 0.92), size: w * 0.48, intensity: intensity)
                    wash(color: accent, at: CGPoint(x: w * 0.90, y: h * 0.90), size: w * 0.52, intensity: intensity)
                    // A soft wash across the middle so the whole screen glows.
                    wash(color: accent, at: CGPoint(x: w * 0.5, y: h * 0.5), size: w * 0.75, intensity: intensity * 0.45)
                    // Keep the edge line so the frame still reads.
                    EdgeGlowView(settings: settings, accent: accent)
                        .opacity(0.7)
                }
            }
        }
        .allowsHitTesting(false)
    }

    /// One soft radial colour wash centred at `point`.
    private func wash(color: Color, at point: CGPoint, size: CGFloat, intensity: CGFloat) -> some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [color.opacity(0.55 * intensity), color.opacity(0.0)],
                    center: .center,
                    startRadius: 0,
                    endRadius: size / 2
                )
            )
            .frame(width: size, height: size)
            .position(point)
            .blur(radius: 40)
    }
}

/// BEAT GLOW — the edge glow, pulsing brighter on every beat.
struct BeatGlowView: View {

    @ObservedObject var settings: SettingsStore
    @ObservedObject var audio: AudioLevelMonitor
    var accent: Color = .white

    var body: some View {
        TimelineView(.animation) { _ in
            let pulse = 1 + CGFloat(audio.beatPulse) * 0.9
            Canvas { context, size in
                guard settings.edgeGlowEnabled else { return }
                let intensity = CGFloat(settings.glowIntensity) * pulse
                let inset: CGFloat = 4
                let rect = CGRect(
                    x: inset, y: inset,
                    width: size.width - inset * 2,
                    height: size.height - inset * 2
                )
                let path = Path(roundedRect: rect, cornerRadius: 28)
                let layers: [(width: CGFloat, alpha: CGFloat, tinted: Bool)] = [
                    (34, 0.06, true),
                    (22, 0.10, true),
                    (12, 0.16, false),
                    (6, 0.30, false),
                    (2, 0.75, false),
                ]
                for layer in layers {
                    let color: Color = (settings.gradientColorCount == 2 && layer.tinted)
                        ? accent : .white
                    context.stroke(
                        path,
                        with: .color(color.opacity(min(1, layer.alpha * intensity))),
                        lineWidth: layer.width
                    )
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// GRADIENT FLOW — the edge glow's colours slowly flow around the frame.
struct GradientFlowView: View {

    @ObservedObject var settings: SettingsStore
    var accent: Color = .white
    var accent2: Color = .white

    var body: some View {
        TimelineView(.animation) { timeline in
            let now = timeline.date.timeIntervalSinceReferenceDate
            let t = now * settings.animationSpeed.timeScale
            // The gradient's anchor travels around the frame over ~12s.
            let phase = (t / 12.0).truncatingRemainder(dividingBy: 1.0) * 2 * .pi
            Canvas { context, size in
                guard settings.edgeGlowEnabled else { return }
                let intensity = settings.glowIntensity
                let inset: CGFloat = 4
                let rect = CGRect(
                    x: inset, y: inset,
                    width: size.width - inset * 2,
                    height: size.height - inset * 2
                )
                let path = Path(roundedRect: rect, cornerRadius: 28)
                // Two anchor points on opposite sides of the frame.
                let cx = size.width / 2
                let cy = size.height / 2
                let rx = size.width / 2
                let ry = size.height / 2
                let start = CGPoint(x: cx + cos(phase) * rx, y: cy + sin(phase) * ry)
                let end = CGPoint(x: cx - cos(phase) * rx, y: cy - sin(phase) * ry)
                let gradient = Gradient(colors: [accent, accent2, accent])
                let layers: [(width: CGFloat, alpha: CGFloat)] = [
                    (28, 0.10), (16, 0.18), (8, 0.32), (3, 0.70),
                ]
                for layer in layers {
                    // Bake the layer alpha into the gradient colours.
                    let faded = Gradient(colors: [
                        accent.opacity(layer.alpha * intensity),
                        accent2.opacity(layer.alpha * intensity),
                        accent.opacity(layer.alpha * intensity),
                    ])
                    context.stroke(
                        path,
                        with: .linearGradient(faded, startPoint: start, endPoint: end),
                        lineWidth: layer.width
                    )
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// RAINBOW — the edge glow slowly cycles through the colour spectrum.
struct RainbowGlowView: View {

    @ObservedObject var settings: SettingsStore

    var body: some View {
        TimelineView(.animation) { timeline in
            let now = timeline.date.timeIntervalSinceReferenceDate
            let t = now * settings.animationSpeed.timeScale
            // Full spectrum cycle over ~20s.
            let hue = (t / 20.0).truncatingRemainder(dividingBy: 1.0)
            Canvas { context, size in
                guard settings.edgeGlowEnabled else { return }
                let intensity = settings.glowIntensity
                let inset: CGFloat = 4
                let rect = CGRect(
                    x: inset, y: inset,
                    width: size.width - inset * 2,
                    height: size.height - inset * 2
                )
                let path = Path(roundedRect: rect, cornerRadius: 28)
                let layers: [(width: CGFloat, alpha: CGFloat, hueShift: Double)] = [
                    (30, 0.08, 0.0),
                    (20, 0.13, 0.08),
                    (12, 0.22, 0.16),
                    (6, 0.38, 0.24),
                    (2, 0.80, 0.32),
                ]
                for layer in layers {
                    let layerHue = (hue + layer.hueShift).truncatingRemainder(dividingBy: 1.0)
                    let color = Color(hue: layerHue, saturation: 0.75, brightness: 1.0)
                    context.stroke(
                        path,
                        with: .color(color.opacity(layer.alpha * intensity)),
                        lineWidth: layer.width
                    )
                }
            }
        }
        .allowsHitTesting(false)
    }
}
