using System.Diagnostics;
using System.Text.Json;
using Lyra.Windows.Core;

namespace Lyra.Windows.Services;

/// <summary>
/// Checks the GitHub releases feed for a newer Lyra version
/// (mirrors the macOS update checker).
/// </summary>
public static class UpdateChecker
{
    private static readonly HttpClient Http = new() { Timeout = TimeSpan.FromSeconds(15) };

    static UpdateChecker()
    {
        Http.DefaultRequestHeaders.UserAgent.ParseAdd("Lyra-Windows/3.0.0");
    }

    public sealed record Result(bool UpdateAvailable, string LatestVersion, string ReleaseUrl, string? Error);

    public static async Task<Result> CheckAsync()
    {
        try
        {
            using var response = await Http.GetAsync(
                "https://api.github.com/repos/VivekGitNinja/Lyra/releases/latest").ConfigureAwait(false);
            if (!response.IsSuccessStatusCode)
                return new Result(false, SettingsStore.Version, "", "Could not reach GitHub.");
            string body = await response.Content.ReadAsStringAsync().ConfigureAwait(false);
            using var doc = JsonDocument.Parse(body);
            string tag = doc.RootElement.TryGetProperty("tag_name", out var t) ? t.GetString() ?? "" : "";
            string url = doc.RootElement.TryGetProperty("html_url", out var u) ? u.GetString() ?? "" : "";
            string latest = tag.TrimStart('v', 'V');
            return new Result(IsNewerVersion(latest, SettingsStore.Version), latest, url, null);
        }
        catch (Exception ex)
        {
            return new Result(false, SettingsStore.Version, "", ex.Message);
        }
    }

    public static bool IsNewerVersion(string latest, string current)
    {
        static int[] Parse(string v)
        {
            string clean = v.Split('-')[0];
            return clean.Split('.')
                .Select(p => int.TryParse(p, out int n) ? n : 0)
                .Concat(new[] { 0, 0, 0 }).Take(3).ToArray();
        }
        var a = Parse(latest);
        var b = Parse(current);
        for (int i = 0; i < 3; i++)
        {
            if (a[i] != b[i]) return a[i] > b[i];
        }
        return false;
    }

    public static void OpenReleasePage(string url)
    {
        if (string.IsNullOrWhiteSpace(url)) return;
        try
        {
            Process.Start(new ProcessStartInfo(url) { UseShellExecute = true });
        }
        catch
        {
            // No browser available: ignore.
        }
    }
}
