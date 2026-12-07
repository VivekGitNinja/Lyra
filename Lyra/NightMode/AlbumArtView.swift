import SwiftUI

/// Large album artwork in the night-mode window, shown above the
/// visualizer when "Show album art" is on. Scales in gently when the
/// track changes, with a soft shadow in the artwork's own colours.
struct AlbumArtView: View {

    @ObservedObject var trackPoller: TrackPoller
    @ObservedObject var settings: SettingsStore

    var body: some View {
        Group {
            if let artwork = trackPoller.artwork {
                Image(nsImage: artwork)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 220, height: 220)
                    .cornerRadius(18)
                    .shadow(
                        color: Color(nsColor: trackPoller.dominantColors.first ?? .white).opacity(0.35),
                        radius: 28, x: 0, y: 10
                    )
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 18)
                        .fill(Color.white.opacity(0.08))
                    Image(systemName: "music.note")
                        .font(.system(size: 64))
                        .foregroundColor(.white.opacity(0.5))
                }
                .frame(width: 220, height: 220)
            }
        }
        .id(trackPoller.track?.identity ?? "no-track")
        .transition(.scale(scale: 0.92).combined(with: .opacity))
        .animation(
            .easeOut(duration: settings.animationSpeed.transitionDuration),
            value: trackPoller.track?.identity
        )
    }
}
