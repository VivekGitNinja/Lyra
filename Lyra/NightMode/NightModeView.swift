import SwiftUI

/// The full-screen night-mode scene: black background, glow / ambience,
/// big clock, album art, visualizer, lyrics and the now-playing widget.
///
/// Everything animates: the whole scene crossfades and slides when the
/// track changes, and each piece has its own entrance animation.
struct NightModeView: View {

    @ObservedObject var trackPoller: TrackPoller
    @ObservedObject var audio: AudioLevelMonitor
    @ObservedObject var settings: SettingsStore
    @ObservedObject var sleepTimer: SleepTimerManager

    @State private var appeared = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            // Glow / ambience layer (edge glow, ambience light, beat glow,
            // gradient flow or rainbow — from Settings).
            GlowEffectView(
                settings: settings,
                audio: audio,
                accent: Color(nsColor: trackPoller.dominantColors.first ?? .white),
                accent2: Color(nsColor: trackPoller.dominantColors.dropFirst().first ?? .white)
            )

            VStack(spacing: 0) {
                if settings.showClock {
                    ClockView(settings: settings)
                        .padding(.top, 56)
                }

                if let remaining = sleepTimer.remainingText {
                    Label("Sleep in \(remaining)", systemImage: "moon.zzz.fill")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.55))
                        .padding(.top, 10)
                }

                Spacer(minLength: 20)

                if settings.showAlbumArt {
                    AlbumArtView(trackPoller: trackPoller, settings: settings)
                        .padding(.bottom, 12)
                }

                if settings.showVisualizer {
                    VisualizerView(
                        audio: audio,
                        settings: settings,
                        accent: Color(nsColor: trackPoller.dominantColors.first ?? .white),
                        accent2: Color(nsColor: trackPoller.dominantColors.dropFirst().first ?? .white),
                        accent3: Color(nsColor: trackPoller.dominantColors.dropFirst(2).first ?? .white)
                    )
                    .frame(width: 420, height: 420)
                }

                if settings.showLyrics {
                    LyricStylesView(lyrics: trackPoller.lyrics, trackPoller: trackPoller, settings: settings)
                        .frame(height: 220)
                        .padding(.top, 4)
                }

                Spacer(minLength: 20)

                NowPlayingWidgetView(trackPoller: trackPoller)
                    .padding(.bottom, 44)
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 24)
            }
            // Crossfade + slide when the track changes.
            .id(trackPoller.track?.identity ?? "no-track")
            .transition(.opacity.combined(with: .move(edge: .bottom)))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(
            .easeInOut(duration: settings.animationSpeed.transitionDuration),
            value: trackPoller.track?.identity
        )
        .onAppear {
            withAnimation(.easeOut(duration: settings.animationSpeed.transitionDuration * 2)) {
                appeared = true
            }
        }
    }
}
