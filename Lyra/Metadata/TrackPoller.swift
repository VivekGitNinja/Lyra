import AppKit
import Combine
import Foundation

/// Polls Spotify / Apple Music once a second and publishes the current
/// track, playback state, position, artwork and synced lyrics.
///
/// AppleScript calls run on a background queue; all @Published updates are
/// dispatched to the main queue.
final class TrackPoller: ObservableObject {

    @Published var track: Track?
    @Published var isPlaying = false
    @Published var position: Double = 0
    @Published var artwork: NSImage?
    /// Dominant colours of the current artwork (for the constellation halo).
    @Published var dominantColors: [NSColor] = []
    /// When `position` was last updated (for smooth interpolation).
    @Published var lastPositionUpdate = Date()

    let lyrics = LyricsStore()

    /// Playback position interpolated smoothly between 1-second polls,
    /// so typewriter lyrics and progress bars move continuously instead
    /// of jumping once a second. Clamped to the track duration.
    func smoothPosition() -> Double {
        guard isPlaying else { return position }
        let elapsed = Date().timeIntervalSince(lastPositionUpdate)
        let duration = track?.duration ?? 0
        guard duration > 0 else { return position }
        return min(duration, max(0, position + elapsed))
    }

    private let bridge = MediaPlayerBridge.shared
    private var timer: DispatchSourceTimer?
    private var lyricTimer: DispatchSourceTimer?

    func start() {
        guard timer == nil else { return }
        let timer = DispatchSource.makeTimerSource(queue: DispatchQueue.global(qos: .userInitiated))
        timer.schedule(deadline: .now(), repeating: 1.0)
        timer.setEventHandler { [weak self] in self?.poll() }
        timer.resume()
        self.timer = timer

        // Word-level lyric highlights need finer updates than the 1 s poll:
        // a 10 Hz tick advances them from the interpolated position.
        let lyricTimer = DispatchSource.makeTimerSource(queue: .main)
        lyricTimer.schedule(deadline: .now(), repeating: 0.1)
        lyricTimer.setEventHandler { [weak self] in
            guard let self = self, self.isPlaying else { return }
            self.lyrics.update(position: self.smoothPosition())
        }
        lyricTimer.resume()
        self.lyricTimer = lyricTimer
    }

    func stop() {
        timer?.cancel()
        timer = nil
        lyricTimer?.cancel()
        lyricTimer = nil
    }

    private func poll() {
        guard let track = bridge.currentTrack() else {
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.track = nil
                self.isPlaying = false
                self.position = 0
                self.artwork = nil
                self.dominantColors = []
                self.lyrics.clear()
            }
            return
        }
        let state = bridge.playbackState()
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let changed = self.track?.identity != track.identity
            self.track = track
            self.isPlaying = state.isPlaying
            self.position = state.position
            self.lastPositionUpdate = Date()
            if changed {
                self.lyrics.load(for: track)
                self.loadArtwork(for: track)
            }
            self.lyrics.update(position: state.position)
        }
    }

    private func loadArtwork(for track: Track) {
        artwork = nil
        dominantColors = []
        if let data = track.artworkData, let image = NSImage(data: data) {
            artwork = image
            dominantColors = DominantColorExtractor.dominantColors(from: image, count: 3)
            return
        }
        guard let url = track.artworkURL else { return }
        let identity = track.identity
        Task {
            guard let (data, _) = try? await URLSession.shared.data(from: url),
                  let image = NSImage(data: data) else { return }
            let colors = DominantColorExtractor.dominantColors(from: image, count: 3)
            await MainActor.run {
                // A slow download must not overwrite a newer track's art.
                guard self.track?.identity == identity else { return }
                self.artwork = image
                self.dominantColors = colors
            }
        }
    }
}
