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
            case .aurora:
                AuroraGlowView(settings: settings, audio: audio, accent: accent, accent2: accent2)
            case .starlight:
                StarlightGlowView(settings: settings, accent: accent)
            case .pulseRings:
                PulseRingsGlowView(settings: settings, audio: audio, accent: accent)
            case .meteor:
                MeteorGlowView(settings: settings, accent: accent, accent2: accent2)
            case .fireflies:
                FirefliesGlowView(settings: settings, audio: audio, accent: accent)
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
            let intensity = CGFloat(settings.glowIntensity) * breatheFactor(now: now)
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

    /// Gentle breathing factor: stronger on each beat in Music Sync mode.
    /// (Kept outside the view builder: a switch statement inside a
    /// TimelineView builder closure breaks Content inference.)
    private func breatheFactor(now: TimeInterval) -> CGFloat {
        let t = now * settings.animationSpeed.timeScale
        let mode: AnimationMode = audio.isActive ? settings.animationMode : .idle
        switch mode {
        case .musicSync:
            return 0.85 + 0.30 * CGFloat(audio.beatPulse)
        case .none:
            return 0.7
        default:
            return 0.9 + 0.10 * CGFloat(sin(t * 0.9))
        }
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


/// Point at distance `d` along a rounded rectangle's perimeter
/// (clockwise from the top-left corner's arc start).
func lyraPerimeterPoint(rect: CGRect, cornerRadius r: CGFloat, distance d: CGFloat) -> CGPoint {
    let w = rect.width, h = rect.height
    let straightW = max(0, w - 2 * r)
    let straightH = max(0, h - 2 * r)
    let arc = CGFloat.pi / 2 * r
    let perimeter = 2 * straightW + 2 * straightH + 4 * arc
    guard perimeter > 0 else { return CGPoint(x: rect.minX, y: rect.minY) }
    var dist = d.truncatingRemainder(dividingBy: perimeter)
    if dist < 0 { dist += perimeter }
    // Top edge (left -> right)
    if dist < straightW { return CGPoint(x: rect.minX + r + dist, y: rect.minY) }
    dist -= straightW
    // Top-right arc
    if dist < arc {
        let a = -CGFloat.pi / 2 + dist / r
        return CGPoint(x: rect.maxX - r + cos(a) * r, y: rect.minY + r + sin(a) * r)
    }
    dist -= arc
    // Right edge
    if dist < straightH { return CGPoint(x: rect.maxX, y: rect.minY + r + dist) }
    dist -= straightH
    // Bottom-right arc
    if dist < arc {
        let a = dist / r
        return CGPoint(x: rect.maxX - r + cos(a) * r, y: rect.maxY - r + sin(a) * r)
    }
    dist -= arc
    // Bottom edge (right -> left)
    if dist < straightW { return CGPoint(x: rect.maxX - r - dist, y: rect.maxY) }
    dist -= straightW
    // Bottom-left arc
    if dist < arc {
        let a = CGFloat.pi / 2 + dist / r
        return CGPoint(x: rect.minX + r + cos(a) * r, y: rect.maxY - r + sin(a) * r)
    }
    dist -= arc
    // Left edge
    if dist < straightH { return CGPoint(x: rect.minX, y: rect.maxY - r - dist) }
    dist -= straightH
    // Top-left arc
    let a = CGFloat.pi + dist / r
    return CGPoint(x: rect.minX + r + cos(a) * r, y: rect.minY + r + sin(a) * r)
}

func lyraPerimeterLength(rect: CGRect, cornerRadius r: CGFloat) -> CGFloat {
    2 * max(0, rect.width - 2 * r) + 2 * max(0, rect.height - 2 * r) + 2 * .pi * r
}

/// AURORA — northern-lights ribbons washing across the top of the
/// screen in the album colours, swelling gently with the music.
struct AuroraGlowView: View {

    @ObservedObject var settings: SettingsStore
    @ObservedObject var audio: AudioLevelMonitor
    var accent: Color = .white
    var accent2: Color = .white

    var body: some View {
        TimelineView(.animation) { timeline in
            let now = timeline.date.timeIntervalSinceReferenceDate
            let t = now * settings.animationSpeed.timeScale
            let intensity = CGFloat(settings.glowIntensity)
            let swell = 0.7 + 0.3 * CGFloat(audio.beatPulse)
            Canvas { context, size in
                guard settings.edgeGlowEnabled else { return }
                let ribbons: [(color: Color, phase: Double, speed: Double, yBase: CGFloat, alpha: CGFloat)] = [
                    (accent, 0.0, 0.22, 0.16, 0.30),
                    (accent2, 2.4, 0.34, 0.26, 0.24),
                    (accent, 4.8, 0.5, 0.36, 0.16),
                ]
                for ribbon in ribbons {
                    let amplitude = size.height * 0.055 * swell
                    var path = Path()
                    let steps = 56
                    for i in 0 ... steps {
                        let x = size.width * CGFloat(i) / CGFloat(steps)
                        let wave = sin(t * ribbon.speed + Double(i) * 0.22 + ribbon.phase)
                            + 0.55 * sin(t * ribbon.speed * 1.9 + Double(i) * 0.09 + ribbon.phase * 1.7)
                        let y = size.height * ribbon.yBase + CGFloat(wave) * amplitude
                        if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                        else { path.addLine(to: CGPoint(x: x, y: y)) }
                    }
                    var body = path
                    body.addLine(to: CGPoint(x: size.width, y: 0))
                    body.addLine(to: CGPoint(x: 0, y: 0))
                    body.closeSubpath()
                    context.fill(
                        body,
                        with: .linearGradient(
                            Gradient(colors: [ribbon.color.opacity(0), ribbon.color.opacity(ribbon.alpha * intensity)]),
                            startPoint: CGPoint(x: 0, y: size.height * ribbon.yBase + amplitude),
                            endPoint: CGPoint(x: 0, y: 0)
                        )
                    )
                    context.stroke(path, with: .color(ribbon.color.opacity(0.5 * intensity)), lineWidth: 1.6)
                }
                // Faint edge line keeps the frame readable.
                let inset: CGFloat = 4
                let rect = CGRect(x: inset, y: inset, width: size.width - inset * 2, height: size.height - inset * 2)
                context.stroke(
                    Path(roundedRect: rect, cornerRadius: 28),
                    with: .color(accent.opacity(0.35 * intensity)),
                    lineWidth: 2
                )
            }
        }
        .allowsHitTesting(false)
    }
}

/// STARLIGHT — tiny stars twinkling along the frame edges over a faint
/// edge glow, like the Lyra constellation wrapped around the screen.
struct StarlightGlowView: View {

    @ObservedObject var settings: SettingsStore
    var accent: Color = .white

    private let starCount = 90

    var body: some View {
        TimelineView(.animation) { timeline in
            let now = timeline.date.timeIntervalSinceReferenceDate
            let t = now * settings.animationSpeed.timeScale
            Canvas { context, size in
                guard settings.edgeGlowEnabled else { return }
                let intensity = CGFloat(settings.glowIntensity)
                let inset: CGFloat = 10
                let rect = CGRect(x: inset, y: inset, width: size.width - inset * 2, height: size.height - inset * 2)
                let perimeter = lyraPerimeterLength(rect: rect, cornerRadius: 28)

                // Faint base edge.
                context.stroke(
                    Path(roundedRect: rect, cornerRadius: 28),
                    with: .color(accent.opacity(0.22 * intensity)),
                    lineWidth: 2
                )

                for i in 0 ..< starCount {
                    let fraction = (Double(i) * 0.6180339887).truncatingRemainder(dividingBy: 1.0)
                    let point = lyraPerimeterPoint(rect: rect, cornerRadius: 28, distance: CGFloat(fraction) * perimeter)
                    // Small inward jitter so stars feel scattered, not beaded.
                    let jitter = CGFloat((Double(i) * 0.381966).truncatingRemainder(dividingBy: 1.0)) * 14 - 7
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let dx = center.x - point.x, dy = center.y - point.y
                    let len = max(1, sqrt(dx * dx + dy * dy))
                    let p = CGPoint(x: point.x + dx / len * jitter, y: point.y + dy / len * jitter)
                    let twinkle = 0.5 + 0.5 * sin(t * (0.9 + fraction * 2.2) + Double(i) * 2.39)
                    let radius: CGFloat = 0.8 + 1.9 * CGFloat(twinkle)
                    let star = Path(ellipseIn: CGRect(x: p.x - radius, y: p.y - radius, width: radius * 2, height: radius * 2))
                    context.fill(star, with: .color(.white.opacity((0.25 + 0.75 * CGFloat(twinkle)) * intensity)))
                    if twinkle > 0.82 {
                        var cross = Path()
                        let arm = radius * 3.4
                        cross.move(to: CGPoint(x: p.x - arm, y: p.y))
                        cross.addLine(to: CGPoint(x: p.x + arm, y: p.y))
                        cross.move(to: CGPoint(x: p.x, y: p.y - arm))
                        cross.addLine(to: CGPoint(x: p.x, y: p.y + arm))
                        context.stroke(cross, with: .color(accent.opacity(0.55 * intensity)), lineWidth: 0.8)
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// PULSE RINGS — rounded rings expanding outward from the centre,
/// launched in rhythm with the beat.
struct PulseRingsGlowView: View {

    @ObservedObject var settings: SettingsStore
    @ObservedObject var audio: AudioLevelMonitor
    var accent: Color = .white

    var body: some View {
        TimelineView(.animation) { timeline in
            let now = timeline.date.timeIntervalSinceReferenceDate
            let t = now * settings.animationSpeed.timeScale
            Canvas { context, size in
                guard settings.edgeGlowEnabled else { return }
                let intensity = CGFloat(settings.glowIntensity)
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let maxRadius = sqrt(size.width * size.width + size.height * size.height) / 2
                // Three rings on a 2.4 s cycle, phase-offset; beat energy
                // brightens them.
                for ring in 0 ..< 3 {
                    let phase = ((t / 2.4) + Double(ring) / 3.0).truncatingRemainder(dividingBy: 1.0)
                    let eased = 1 - pow(1 - phase, 2)
                    let radius = CGFloat(eased) * maxRadius
                    let alpha = (1 - CGFloat(phase)) * (0.10 + 0.30 * CGFloat(audio.beatPulse)) * intensity
                    let rect = CGRect(
                        x: center.x - radius, y: center.y - radius * 0.62,
                        width: radius * 2, height: radius * 1.24
                    )
                    context.stroke(
                        Path(roundedRect: rect, cornerRadius: radius * 0.3),
                        with: .color(accent.opacity(alpha)),
                        lineWidth: 2.5
                    )
                }
                // Edge line.
                let inset: CGFloat = 4
                let frame = CGRect(x: inset, y: inset, width: size.width - inset * 2, height: size.height - inset * 2)
                context.stroke(
                    Path(roundedRect: frame, cornerRadius: 28),
                    with: .color(accent.opacity(0.4 * intensity)),
                    lineWidth: 2
                )
            }
        }
        .allowsHitTesting(false)
    }
}

/// METEOR — a comet head racing around the frame with a long decaying
/// trail (in the spirit of WLED's Meteor / Sinelon effects).
struct MeteorGlowView: View {

    @ObservedObject var settings: SettingsStore
    var accent: Color = .white
    var accent2: Color = .white

    var body: some View {
        TimelineView(.animation) { timeline in
            let now = timeline.date.timeIntervalSinceReferenceDate
            let t = now * settings.animationSpeed.timeScale
            Canvas { context, size in
                guard settings.edgeGlowEnabled else { return }
                let intensity = CGFloat(settings.glowIntensity)
                let inset: CGFloat = 6
                let rect = CGRect(x: inset, y: inset, width: size.width - inset * 2, height: size.height - inset * 2)
                let corner: CGFloat = 28
                let perimeter = lyraPerimeterLength(rect: rect, cornerRadius: corner)

                // Faint base edge.
                context.stroke(
                    Path(roundedRect: rect, cornerRadius: corner),
                    with: .color(accent.opacity(0.18 * intensity)),
                    lineWidth: 2
                )

                // Two comets chasing each other (album colour + white).
                let comets: [(color: Color, offset: Double, speed: Double)] = [
                    (accent, 0.0, 0.16),
                    (.white, 0.5, 0.16),
                ]
                for comet in comets {
                    let headDistance = CGFloat(((t * comet.speed + comet.offset)).truncatingRemainder(dividingBy: 1.0)) * perimeter
                    let trailLength = perimeter * 0.22
                    let segments = 42
                    for s in 0 ..< segments {
                        let f = CGFloat(s) / CGFloat(segments)
                        let d = headDistance - f * trailLength
                        let p1 = lyraPerimeterPoint(rect: rect, cornerRadius: corner, distance: d)
                        let p2 = lyraPerimeterPoint(rect: rect, cornerRadius: corner, distance: d - trailLength / CGFloat(segments))
                        var seg = Path()
                        seg.move(to: p1)
                        seg.addLine(to: p2)
                        let alpha = pow(1 - f, 1.8) * 0.95 * intensity
                        let width: CGFloat = 5.5 * (1 - f) + 1.2
                        context.stroke(seg, with: .color(comet.color.opacity(alpha)), lineWidth: width)
                    }
                    // Bright head.
                    let head = lyraPerimeterPoint(rect: rect, cornerRadius: corner, distance: headDistance)
                    let headDot = Path(ellipseIn: CGRect(x: head.x - 4, y: head.y - 4, width: 8, height: 8))
                    context.fill(headDot, with: .color(comet.color.opacity(0.95 * intensity)))
                    let halo = Path(ellipseIn: CGRect(x: head.x - 11, y: head.y - 11, width: 22, height: 22))
                    context.fill(halo, with: .color(comet.color.opacity(0.18 * intensity)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// FIREFLIES — soft glowing dots drifting and pulsing across the whole
/// screen, brighter on the beat.
struct FirefliesGlowView: View {

    @ObservedObject var settings: SettingsStore
    @ObservedObject var audio: AudioLevelMonitor
    var accent: Color = .white

    private let fireflyCount = 42

    var body: some View {
        TimelineView(.animation) { timeline in
            let now = timeline.date.timeIntervalSinceReferenceDate
            let t = now * settings.animationSpeed.timeScale
            Canvas { context, size in
                guard settings.edgeGlowEnabled else { return }
                let intensity = CGFloat(settings.glowIntensity)
                for i in 0 ..< fireflyCount {
                    let seedA = (Double(i) * 0.6180339887).truncatingRemainder(dividingBy: 1.0)
                    let seedB = (Double(i) * 0.7548776662).truncatingRemainder(dividingBy: 1.0)
                    // Slow wander: base position + layered sine drift.
                    let driftX = sin(t * (0.11 + seedA * 0.13) + Double(i) * 1.31) * 0.09
                        + sin(t * 0.047 + Double(i) * 2.7) * 0.05
                    let driftY = cos(t * (0.09 + seedB * 0.12) + Double(i) * 0.97) * 0.08
                        + cos(t * 0.061 + Double(i) * 1.9) * 0.04
                    let x = (CGFloat(seedA) + CGFloat(driftX)) * size.width
                    let y = (CGFloat(seedB) + CGFloat(driftY)) * size.height
                    let pulse = 0.5 + 0.5 * sin(t * (0.8 + seedA * 1.6) + Double(i) * 2.13)
                    let beatBoost = 1 + CGFloat(audio.beatPulse) * 0.7
                    let radius: CGFloat = (1.4 + 2.6 * CGFloat(pulse)) * beatBoost
                    let alpha = (0.18 + 0.72 * CGFloat(pulse)) * intensity
                    let color = i % 3 == 0 ? accent : .white
                    let glow = Path(ellipseIn: CGRect(x: x - radius * 3, y: y - radius * 3, width: radius * 6, height: radius * 6))
                    context.fill(glow, with: .color(color.opacity(alpha * 0.16)))
                    let dot = Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
                    context.fill(dot, with: .color(color.opacity(alpha)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}
