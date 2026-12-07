import SwiftUI

/// A soft white glow hugging the inside edges of the night-mode window,
/// like light spilling in from the frame of the screen.
///
/// The glow is faked with layered strokes (wide + faint outside, narrow +
/// bright inside) so no blur filter is needed. Intensity comes from settings.
/// With the "2 colours" gradient setting, the outer layers are tinted with
/// the current track's dominant album colour; otherwise the glow is white.
struct EdgeGlowView: View {

    @ObservedObject var settings: SettingsStore
    /// Dominant album colour (from the current track's artwork), if known.
    var accent: Color = .white

    var body: some View {
        Canvas { context, size in
            guard settings.edgeGlowEnabled else { return }
            let intensity = settings.glowIntensity
            let inset: CGFloat = 4
            let rect = CGRect(
                x: inset,
                y: inset,
                width: size.width - inset * 2,
                height: size.height - inset * 2
            )
            let path = Path(roundedRect: rect, cornerRadius: 28)
            // (line width, alpha, tinted?) — wide and faint first, narrow
            // and bright last. Tinted layers use the album colour.
            let layers: [(width: CGFloat, alpha: CGFloat, tinted: Bool)] = [
                (30, 0.05, true),
                (20, 0.08, true),
                (12, 0.13, false),
                (6, 0.25, false),
                (2, 0.65, false),
            ]
            for layer in layers {
                let color: Color = (settings.gradientColorCount == 2 && layer.tinted)
                    ? accent
                    : .white
                context.stroke(
                    path,
                    with: .color(color.opacity(layer.alpha * intensity)),
                    lineWidth: layer.width
                )
            }
        }
        .allowsHitTesting(false)
    }
}
