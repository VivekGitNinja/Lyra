import Foundation

/// Minimal client for the free LRCLIB lyrics API (https://lrclib.net).
/// No API key needed. Returns synced (LRC) lyrics for a track, if available.
enum LRCLIBClient {

    static func fetchLyrics(
        trackName: String,
        artistName: String,
        albumName: String,
        duration: Double
    ) async -> String? {
        var components = URLComponents(string: "https://lrclib.net/api/get")!
        components.queryItems = [
            URLQueryItem(name: "track_name", value: trackName),
            URLQueryItem(name: "artist_name", value: artistName),
            URLQueryItem(name: "album_name", value: albumName),
            URLQueryItem(name: "duration", value: String(Int(duration.rounded()))),
        ]
        guard let url = components.url else { return nil }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
            if let instrumental = json["instrumental"] as? Bool, instrumental { return nil }
            return json["syncedLyrics"] as? String
        } catch {
            return nil
        }
    }
}
