using System.Text.RegularExpressions;

namespace Lyra.Windows.Lyrics;

/// <summary>One word of a lyric line, with its own (interpolated) timing.</summary>
public sealed record LyricWord(string Text, double StartTime, double EndTime);

/// <summary>One synced lyric line with word-level timing.</summary>
public sealed record LyricLine(double StartTime, IReadOnlyList<LyricWord> Words)
{
    public string Text => string.Join(" ", Words.Select(w => w.Text));
}

/// <summary>
/// Parses LRC lyrics into lines with word-level timing. LRCLIB returns
/// line-level LRC ([mm:ss.xx]line text); words inside a line share the
/// line's time span, split by character length (mirrors macOS).
/// </summary>
public static partial class LyricsParser
{
    [GeneratedRegex(@"^\[(\d+):(\d+(?:\.\d+)?)\]\s*(.*)$")]
    private static partial Regex LineRegex();

    [GeneratedRegex(@"<[^>]+>")]
    private static partial Regex WordTagRegex();

    public static List<LyricLine> Parse(string lrc)
    {
        var timed = new List<(double StartTime, string Text)>();
        foreach (string rawLine in lrc.Split('\n'))
        {
            string line = rawLine.Trim();
            var match = LineRegex().Match(line);
            if (!match.Success) continue;
            double minutes = double.TryParse(match.Groups[1].Value, out double m) ? m : 0;
            double seconds = double.TryParse(match.Groups[2].Value,
                System.Globalization.NumberStyles.Float,
                System.Globalization.CultureInfo.InvariantCulture, out double s) ? s : 0;
            // Strip any enhanced-LRC word tags like <00:12.34>.
            string text = WordTagRegex().Replace(match.Groups[3].Value, "").Trim();
            if (text.Length == 0) continue;
            timed.Add((minutes * 60 + seconds, text));
        }

        timed.Sort((a, b) => a.StartTime.CompareTo(b.StartTime));

        var lines = new List<LyricLine>();
        for (int index = 0; index < timed.Count; index++)
        {
            var entry = timed[index];
            double nextStart = index + 1 < timed.Count ? timed[index + 1].StartTime : entry.StartTime + 4.0;
            double lineDuration = Math.Max(0.5, nextStart - entry.StartTime);
            string[] words = entry.Text.Split(' ', StringSplitOptions.RemoveEmptyEntries);
            if (words.Length == 0) continue;
            int totalLength = words.Sum(w => Math.Max(1, w.Length));
            double cursor = entry.StartTime;
            var lyricWords = new List<LyricWord>();
            for (int wi = 0; wi < words.Length; wi++)
            {
                double share = lineDuration * Math.Max(1, words[wi].Length) / totalLength;
                double wordDuration = Math.Max(0.12, share);
                double end = wi == words.Length - 1 ? entry.StartTime + lineDuration : cursor + wordDuration;
                lyricWords.Add(new LyricWord(words[wi], cursor, end));
                cursor += wordDuration;
            }
            lines.Add(new LyricLine(entry.StartTime, lyricWords));
        }
        return lines;
    }
}
