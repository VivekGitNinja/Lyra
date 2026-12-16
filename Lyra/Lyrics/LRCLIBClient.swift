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
        if let exact = await fetchJSON(url) {
            if let instrumental = exact["instrumental"] as? Bool, instrumental { return nil }
            if let synced = exact["syncedLyrics"] as? String, !synced.isEmpty { return synced }
        }
        // Exact match missed (common when album/duration metadata differs):
        // fall back to search and take the closest-duration synced result.
        return await searchFallback(trackName: trackName, artistName: artistName, duration: duration)
    }

    private static func fetchJSON(_ url: URL) async -> [String: Any]? {
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            return try JSONSerialization.jsonObject(with: data) as? [String: Any]
        } catch {
            return nil
        }
    }

    private static func searchFallback(trackName: String, artistName: String, duration: Double) async -> String? {
        var components = URLComponents(string: "https://lrclib.net/api/search")!
        components.queryItems = [
            URLQueryItem(name: "track_name", value: trackName),
            URLQueryItem(name: "artist_name", value: artistName),
        ]
        guard let url = components.url else { return nil }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            guard let results = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return nil }
            let synced = results.filter {
                ($0["syncedLyrics"] as? String)?.isEmpty == false
                    && ($0["instrumental"] as? Bool) != true
            }
            guard !synced.isEmpty else { return nil }
            let best = synced.min {
                let d0 = abs((($0["duration"] as? Double) ?? 0) - duration)
                let d1 = abs((($1["duration"] as? Double) ?? 0) - duration)
                return d0 < d1
            }
            return best?["syncedLyrics"] as? String
        } catch {
            return nil
        }
    }
}
