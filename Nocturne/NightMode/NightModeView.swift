import SwiftUI

/// The full-screen night-mode scene: black background, edge glow, big clock,
/// radial visualizer, constellation lyrics and the now-playing widget.
struct NightModeView: View {

    @ObservedObject var trackPoller: TrackPoller
    @ObservedObject var audio: AudioLevelMonitor
    @ObservedObject var settings: SettingsStore

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            EdgeGlowView(
                settings: settings,
                accent: Color(nsColor: trackPoller.dominantColors.first ?? .white)
            )

            VStack(spacing: 0) {
                if settings.showClock {
                    ClockView()
                        .padding(.top, 56)
                }

                Spacer(minLength: 20)

                if settings.showVisualizer {
                    RadialVisualizerView(audio: audio, settings: settings)
                        .frame(width: 420, height: 420)
                }

                if settings.showLyrics {
                    ConstellationLyricsView(lyrics: trackPoller.lyrics, trackPoller: trackPoller)
                        .frame(height: 220)
                        .padding(.top, 4)
                }

                Spacer(minLength: 20)

                NowPlayingWidgetView(trackPoller: trackPoller)
                    .padding(.bottom, 44)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
