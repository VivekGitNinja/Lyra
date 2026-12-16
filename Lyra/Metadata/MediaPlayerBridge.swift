import AppKit
import Foundation

/// Which player is currently active.
enum PlayerSource {
    case spotify
    case appleMusic
}

/// Reads and controls playback in Spotify and Apple Music via AppleScript.
///
/// All calls are synchronous (AppleScript) — call from a background queue.
/// The app needs Automation permission for Spotify / Apple Music on first use.
final class MediaPlayerBridge {

    static let shared = MediaPlayerBridge()

    private init() {}

    /// The track currently playing in the active player, if any.
    func currentTrack() -> Track? {
        guard let source = activeSource() else { return nil }
        switch source {
        case .spotify: return spotifyTrack()
        case .appleMusic: return appleMusicTrack()
        }
    }

    /// (isPlaying, position in seconds) for the active player.
    func playbackState() -> (isPlaying: Bool, position: Double) {
        guard let source = activeSource() else { return (false, 0) }
        let script: String
        switch source {
        case .spotify:
            script = "tell application \"Spotify\" to return (player state as string) & \"|\" & (player position as string)"
        case .appleMusic:
            script = "tell application \"Music\" to return (player state as string) & \"|\" & (player position as string)"
        }
        guard let text = runAppleScript(script) else { return (false, 0) }
        let parts = text.split(separator: "|", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return (false, 0) }
        return (parts[0] == "playing", Double(parts[1]) ?? 0)
    }

    func playPause() {
        guard let source = activeSource() else { return }
        switch source {
        case .spotify: _ = runAppleScript("tell application \"Spotify\" to playpause")
        case .appleMusic: _ = runAppleScript("tell application \"Music\" to playpause")
        }
    }

    func next() {
        guard let source = activeSource() else { return }
        switch source {
        case .spotify: _ = runAppleScript("tell application \"Spotify\" to next track")
        case .appleMusic: _ = runAppleScript("tell application \"Music\" to next track")
        }
    }

    func previous() {
        guard let source = activeSource() else { return }
        switch source {
        case .spotify: _ = runAppleScript("tell application \"Spotify\" to previous track")
        case .appleMusic: _ = runAppleScript("tell application \"Music\" to previous track")
        }
    }

    func seek(to seconds: Double) {
        guard seconds.isFinite else { return }
        let seconds = max(0, seconds)
        guard let source = activeSource() else { return }
        switch source {
        case .spotify:
            _ = runAppleScript("tell application \"Spotify\" to set player position to \(seconds)")
        case .appleMusic:
            _ = runAppleScript("tell application \"Music\" to set player position to \(seconds)")
        }
    }

    /// Raw artwork bytes for the current Apple Music track, if available.
    /// Cached per track identity: artwork is fetched once per track, not
    /// on every one-second poll.
    func appleMusicArtworkData(identity: String) -> Data? {
        if let cached = artworkCache, cached.identity == identity { return cached.data }
        let script = "tell application \"Music\" to return data of artwork 1 of current track"
        guard let descriptor = runAppleScriptDescriptor(script) else { return nil }
        let data = descriptor.data as Data?
        artworkCache = (identity, data)
        return data
    }

    private var artworkCache: (identity: String, data: Data?)?

    // MARK: - Private

    /// Prefers a player that is actually playing, then any running player.
    private func activeSource() -> PlayerSource? {
        if isPlaying(.spotify) { return .spotify }
        if isPlaying(.appleMusic) { return .appleMusic }
        if isAppRunning("Spotify") { return .spotify }
        if isAppRunning("Music") { return .appleMusic }
        return nil
    }

    private func isPlaying(_ source: PlayerSource) -> Bool {
        guard isAppRunning(source == .spotify ? "Spotify" : "Music") else { return false }
        let script = source == .spotify
            ? "tell application \"Spotify\" to return player state as string"
            : "tell application \"Music\" to return player state as string"
        return runAppleScript(script) == "playing"
    }

    private func isAppRunning(_ name: String) -> Bool {
        runAppleScript("application \"\(name)\" is running") == "true"
    }

    private func spotifyTrack() -> Track? {
        // Delimiter unlikely to appear in song metadata.
        let script = """
        tell application "Spotify"
            set tName to name of current track
            set tArtist to artist of current track
            set tAlbum to album of current track
            set tDuration to duration of current track
            set tArtwork to artwork url of current track
            return tName & "␞" & tArtist & "␞" & tAlbum & "␞" & tDuration & "␞" & tArtwork
        end tell
        """
        guard let text = runAppleScript(script) else { return nil }
        let parts = text.split(separator: "␞", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 5 else { return nil }
        // Spotify reports duration in milliseconds.
        let duration = (Double(parts[3]) ?? 0) / 1000.0
        return Track(
            title: parts[0],
            artist: parts[1],
            album: parts[2],
            duration: duration,
            artworkURL: URL(string: parts[4]),
            artworkData: nil
        )
    }

    private func appleMusicTrack() -> Track? {
        let script = """
        tell application "Music"
            set tName to name of current track
            set tArtist to artist of current track
            set tAlbum to album of current track
            set tDuration to duration of current track
            return tName & "␞" & tArtist & "␞" & tAlbum & "␞" & tDuration
        end tell
        """
        guard let text = runAppleScript(script) else { return nil }
        let parts = text.split(separator: "␞", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 4 else { return nil }
        let identity = "\(parts[0]) — \(parts[1]) — \(parts[2])"
        return Track(
            title: parts[0],
            artist: parts[1],
            album: parts[2],
            duration: Double(parts[3]) ?? 0,
            artworkURL: nil,
            artworkData: appleMusicArtworkData(identity: identity)
        )
    }

    /// Runs AppleScript and returns its string result, or nil on error.
    private func runAppleScript(_ source: String) -> String? {
        runAppleScriptDescriptor(source)?.stringValue
    }

    private func runAppleScriptDescriptor(_ source: String) -> NSAppleEventDescriptor? {
        var error: NSDictionary?
        guard let script = NSAppleScript(source: source) else { return nil }
        let result = script.executeAndReturnError(&error)
        if error != nil { return nil }
        return result
    }
}
