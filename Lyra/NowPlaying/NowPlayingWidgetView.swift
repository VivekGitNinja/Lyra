import SwiftUI

/// The small rounded glass card at the bottom of the night-mode window:
/// artwork thumbnail, track title, artist, a seekable progress bar with
/// elapsed / remaining time, and prev / play-pause / next buttons.
struct NowPlayingWidgetView: View {

    @ObservedObject var trackPoller: TrackPoller

    @State private var dragFraction: Double?
    @State private var appeared = false

    var body: some View {
        let track = trackPoller.track ?? .placeholder
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                if let artwork = trackPoller.artwork {
                    Image(nsImage: artwork)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 44, height: 44)
                        .cornerRadius(8)
                        .id(trackPoller.track?.identity ?? "no-track")
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.white.opacity(0.12))
                        Image(systemName: "music.note")
                            .foregroundColor(.white.opacity(0.7))
                    }
                    .frame(width: 44, height: 44)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text(track.artist)
                        .font(.system(size: 13, weight: .regular, design: .rounded))
                        .foregroundColor(.white.opacity(0.6))
                        .lineLimit(1)
                }
                Spacer()
            }

            // Progress bar (drag to seek) + elapsed / remaining time.
            // A 10 Hz timeline keeps the bar and times moving smoothly
            // between the poller's one-second updates.
            TimelineView(.periodic(from: .now, by: 0.1)) { _ in
                VStack(spacing: 4) {
                    SeekBar(
                        fraction: dragFraction ?? progressFraction,
                        onDrag: { fraction in dragFraction = fraction },
                        onSeek: { fraction in
                            dragFraction = nil
                            MediaPlayerBridge.shared.seek(to: fraction * track.duration)
                        }
                    )
                    .frame(height: 12)
                    HStack {
                        Text(formatTime(displayPosition))
                        Spacer()
                        Text("-" + formatTime(remainingTime))
                    }
                    .font(.system(size: 11, weight: .regular, design: .rounded))
                    .foregroundColor(.white.opacity(0.55))
                }
            }

            // Playback controls.
            HStack(spacing: 28) {
                Button(action: { MediaPlayerBridge.shared.previous() }) {
                    Image(systemName: "backward.fill")
                        .font(.system(size: 18))
                        .foregroundColor(.white)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Previous track")
                Button(action: { MediaPlayerBridge.shared.playPause() }) {
                    Image(systemName: trackPoller.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 22))
                        .foregroundColor(.white)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(trackPoller.isPlaying ? "Pause" : "Play")
                Button(action: { MediaPlayerBridge.shared.next() }) {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 18))
                        .foregroundColor(.white)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Next track")
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .frame(width: 380)
        .background(.ultraThinMaterial)
        .cornerRadius(20)
        .shadow(color: .black.opacity(0.5), radius: 20, x: 0, y: 8)
        // Entrance: slides up and fades in when night mode appears.
        .scaleEffect(appeared ? 1 : 0.94)
        .opacity(appeared ? 1 : 0)
        .onAppear {
            withAnimation(.easeOut(duration: 0.4)) { appeared = true }
        }
        .animation(.easeInOut(duration: 0.25), value: trackPoller.track?.identity)
    }

    private var progressFraction: Double {
        let track = trackPoller.track
        guard let duration = track?.duration, duration > 0 else { return 0 }
        return min(1, max(0, trackPoller.smoothPosition() / duration))
    }

    /// Position shown in the time labels (follows the drag while seeking).
    private var displayPosition: Double {
        if let dragFraction = dragFraction {
            return dragFraction * (trackPoller.track?.duration ?? 0)
        }
        return trackPoller.smoothPosition()
    }

    private var remainingTime: Double {
        let duration = trackPoller.track?.duration ?? 0
        return max(0, duration - trackPoller.smoothPosition())
    }

    private func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return "\(total / 60):\(String(format: "%02d", total % 60))"
    }
}

/// A slim progress track; dragging anywhere on it seeks the track, with
/// live feedback while the pointer moves.
private struct SeekBar: View {
    let fraction: Double
    let onDrag: (Double) -> Void
    let onSeek: (Double) -> Void

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.white.opacity(0.18))
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.white.opacity(0.9))
                    .frame(width: max(0, geometry.size.width * fraction))
                // Thumb.
                Circle()
                    .fill(Color.white)
                    .frame(width: 10, height: 10)
                    .offset(x: max(0, geometry.size.width * fraction) - 5)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        onDrag(min(1, max(0, value.location.x / geometry.size.width)))
                    }
                    .onEnded { value in
                        let fraction = min(1, max(0, value.location.x / geometry.size.width))
                        onSeek(fraction)
                    }
            )
        }
    }
}
