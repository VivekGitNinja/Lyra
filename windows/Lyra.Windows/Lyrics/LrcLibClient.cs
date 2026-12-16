using System.Text.Json;

namespace Lyra.Windows.Lyrics;

/// <summary>
/// Minimal client for the free LRCLIB lyrics API (https://lrclib.net).
/// No API key needed. Exact-match first, then a search fallback taking
/// the closest-duration synced result (mirrors macOS).
/// </summary>
public static class LrcLibClient
{
    private static readonly HttpClient Http = new()
    {
        Timeout = TimeSpan.FromSeconds(15),
    };

    static LrcLibClient()
    {
        Http.DefaultRequestHeaders.UserAgent.ParseAdd("Lyra-Windows/3.0.0 (https://github.com/VivekGitNinja/Lyra)");
    }

    public static async Task<string?> FetchLyricsAsync(
        string trackName, string artistName, string albumName, double duration,
        CancellationToken cancellationToken = default)
    {
        string getUrl = "https://lrclib.net/api/get"
            + $"?track_name={Uri.EscapeDataString(trackName)}"
            + $"&artist_name={Uri.EscapeDataString(artistName)}"
            + $"&album_name={Uri.EscapeDataString(albumName)}"
            + $"&duration={(int)Math.Round(duration)}";
        var exact = await FetchJsonAsync(getUrl, cancellationToken).ConfigureAwait(false);
        if (exact is { } root)
        {
            if (root.TryGetProperty("instrumental", out var inst) && inst.ValueKind == JsonValueKind.True)
                return null;
            if (root.TryGetProperty("syncedLyrics", out var synced)
                && synced.ValueKind == JsonValueKind.String
                && !string.IsNullOrEmpty(synced.GetString()))
                return synced.GetString();
        }
        // Exact match missed: fall back to search.
        return await SearchFallbackAsync(trackName, artistName, duration, cancellationToken).ConfigureAwait(false);
    }

    private static async Task<JsonElement?> FetchJsonAsync(string url, CancellationToken ct)
    {
        try
        {
            using var response = await Http.GetAsync(url, ct).ConfigureAwait(false);
            if (!response.IsSuccessStatusCode) return null;
            string body = await response.Content.ReadAsStringAsync(ct).ConfigureAwait(false);
            using var doc = JsonDocument.Parse(body);
            return doc.RootElement.Clone();
        }
        catch
        {
            return null;
        }
    }

    private static async Task<string?> SearchFallbackAsync(
        string trackName, string artistName, double duration, CancellationToken ct)
    {
        string url = "https://lrclib.net/api/search"
            + $"?track_name={Uri.EscapeDataString(trackName)}"
            + $"&artist_name={Uri.EscapeDataString(artistName)}";
        try
        {
            using var response = await Http.GetAsync(url, ct).ConfigureAwait(false);
            if (!response.IsSuccessStatusCode) return null;
            string body = await response.Content.ReadAsStringAsync(ct).ConfigureAwait(false);
            using var doc = JsonDocument.Parse(body);
            if (doc.RootElement.ValueKind != JsonValueKind.Array) return null;

            string? best = null;
            double bestDelta = double.MaxValue;
            foreach (var item in doc.RootElement.EnumerateArray())
            {
                if (item.TryGetProperty("instrumental", out var inst) && inst.ValueKind == JsonValueKind.True)
                    continue;
                if (!item.TryGetProperty("syncedLyrics", out var synced)
                    || synced.ValueKind != JsonValueKind.String
                    || string.IsNullOrEmpty(synced.GetString()))
                    continue;
                double d = item.TryGetProperty("duration", out var dur) && dur.ValueKind == JsonValueKind.Number
                    ? dur.GetDouble() : 0;
                double delta = Math.Abs(d - duration);
                if (delta < bestDelta)
                {
                    bestDelta = delta;
                    best = synced.GetString();
                }
            }
            return best;
        }
        catch
        {
            return null;
        }
    }
}
