using Lyra.Windows.Core;

namespace Lyra.Windows.Lyrics;

/// <summary>
/// Holds the current track's synced lyrics and tracks which line/word is
/// being sung. <see cref="Update"/> is called at ~10 Hz with the smooth
/// playback position (mirrors macOS).
/// </summary>
public sealed class LyricsStore
{
    private string _trackIdentity = "";

    public IReadOnlyList<LyricLine> Lines { get; private set; } = Array.Empty<LyricLine>();
    public LyricLine? CurrentLine { get; private set; }
    public int CurrentLineIndex { get; private set; } = -1;
    public int CurrentWordIndex { get; private set; } = -1;
    public double CurrentWordProgress { get; private set; }
    public bool HasLyrics => Lines.Count > 0;

    /// <summary>Start time of the line after the current one, if any.</summary>
    public double? NextLineStart =>
        CurrentLineIndex >= 0 && CurrentLineIndex + 1 < Lines.Count
            ? Lines[CurrentLineIndex + 1].StartTime
            : null;

    public void Load(Track track)
    {
        if (track.Identity == _trackIdentity) return;
        _trackIdentity = track.Identity;
        Lines = Array.Empty<LyricLine>();
        CurrentLine = null;
        CurrentLineIndex = -1;
        CurrentWordIndex = -1;
        if (track.Title == Track.Placeholder.Title) return;

        string identity = track.Identity;
        _ = Task.Run(async () =>
        {
            string? lrc = await LrcLibClient.FetchLyricsAsync(
                track.Title, track.Artist, track.Album, track.Duration).ConfigureAwait(false);
            if (lrc == null || identity != _trackIdentity) return;
            var parsed = LyricsParser.Parse(lrc);
            if (identity != _trackIdentity) return;
            Lines = parsed;
        });
    }

    public void Clear()
    {
        _trackIdentity = "";
        Lines = Array.Empty<LyricLine>();
        CurrentLine = null;
        CurrentLineIndex = -1;
        CurrentWordIndex = -1;
        CurrentWordProgress = 0;
    }

    /// <summary>Called ~10×/s with the smooth playback position (seconds).</summary>
    public void Update(double position)
    {
        if (Lines.Count == 0) return;
        int lineIndex = -1;
        for (int i = Lines.Count - 1; i >= 0; i--)
        {
            if (Lines[i].StartTime <= position) { lineIndex = i; break; }
        }
        if (lineIndex < 0)
        {
            CurrentLine = null;
            CurrentLineIndex = -1;
            CurrentWordIndex = -1;
            return;
        }
        CurrentLineIndex = lineIndex;
        CurrentLine = Lines[lineIndex];
        int wordIndex = -1;
        double progress = 0;
        for (int i = CurrentLine.Words.Count - 1; i >= 0; i--)
        {
            var word = CurrentLine.Words[i];
            if (word.StartTime <= position)
            {
                wordIndex = i;
                double span = Math.Max(0.05, word.EndTime - word.StartTime);
                progress = Math.Clamp((position - word.StartTime) / span, 0, 1);
                break;
            }
        }
        CurrentWordIndex = wordIndex;
        CurrentWordProgress = progress;
    }
}
