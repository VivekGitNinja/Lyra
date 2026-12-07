import AppKit
import Foundation

/// A track currently playing in Spotify or Apple Music.
struct Track: Equatable {
    let title: String
    let artist: String
    let album: String
    /// Duration in seconds.
    let duration: Double
    /// Spotify artwork URL (downloaded by the poller).
    let artworkURL: URL?
    /// Apple Music raw artwork bytes (from AppleScript), if available.
    let artworkData: Data?

    /// Stable identity used to detect track changes.
    var identity: String { "\(title) — \(artist) — \(album)" }

    static let placeholder = Track(
        title: "No track playing",
        artist: "Play something on Spotify or Apple Music",
        album: "",
        duration: 0,
        artworkURL: nil,
        artworkData: nil
    )
}
