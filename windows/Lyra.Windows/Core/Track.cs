namespace Lyra.Windows.Core;

/// <summary>A track currently playing (from the Windows media session).</summary>
public sealed record Track(
    string Title,
    string Artist,
    string Album,
    double Duration,
    byte[]? ArtworkData)
{
    /// <summary>Stable identity used to detect track changes.</summary>
    public string Identity => $"{Title} — {Artist} — {Album}";

    public static readonly Track Placeholder = new(
        "No track playing",
        "Play something in Spotify or any media app",
        "",
        0,
        null);
}
