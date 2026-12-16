using Avalonia;
using Avalonia.Controls;
using Avalonia.Media;
using Lyra.Windows.Core;
using Lyra.Windows.Lyrics;

namespace Lyra.Windows.Rendering;

/// <summary>
/// All 6 lyric styles, ported from the macOS LyricStylesView.
/// Renders the current line (and a faint next line) inside its bounds.
/// </summary>
public sealed class LyricsControl : Control
{
    private readonly LyricsStore _lyrics;
    private readonly Func<LyraSettings> _settings;
    private readonly Func<IReadOnlyList<Rgb>> _accents;
    private readonly Func<double> _smoothPosition;

    // Bounce spring state per word (keyed by word index in current line).
    private readonly Dictionary<int, (double Offset, double Velocity)> _bounce = new();
    private int _bounceLine = -1;
    private double _lastRender;

    public LyricsControl(LyricsStore lyrics, Func<LyraSettings> settings,
        Func<IReadOnlyList<Rgb>> accents, Func<double> smoothPosition)
    {
        _lyrics = lyrics;
        _settings = settings;
        _accents = accents;
        _smoothPosition = smoothPosition;
        IsHitTestVisible = false;
    }

    public override void Render(DrawingContext ctx)
    {
        base.Render(ctx);
        var s = _settings();
        if (!s.ShowLyrics) return;
        double now = RenderClock.Now;
        var size = Bounds.Size;
        var center = new Point(size.Width / 2, size.Height / 2);

        if (!_lyrics.HasLyrics)
        {
            Draw.TextCentered(ctx, "♪", center, 30, Rgb.White.WithAlpha(0.35));
            return;
        }
        if (_lyrics.CurrentLine == null)
        {
            // Before the first line: show what's coming, faintly.
            if (_lyrics.Lines.Count > 0)
                Draw.TextCentered(ctx, _lyrics.Lines[0].Text, center, 22, Rgb.White.WithAlpha(0.35));
            return;
        }

        switch (s.LyricStyle)
        {
            case LyricStyle.Constellation: DrawConstellation(ctx, s, size, now); break;
            case LyricStyle.Karaoke: DrawKaraoke(ctx, s, size, now); break;
            case LyricStyle.Fade: DrawFade(ctx, s, size, now); break;
            case LyricStyle.Typewriter: DrawTypewriter(ctx, s, size, now); break;
            case LyricStyle.Bounce: DrawBounce(ctx, s, size, now); break;
            case LyricStyle.Ticker: DrawTicker(ctx, s, size, now); break;
        }
    }

    private Rgb Accent => Draw.Accent(_accents(), 0);

    private string NextLineText
    {
        get
        {
            int i = _lyrics.CurrentLineIndex;
            return i >= 0 && i + 1 < _lyrics.Lines.Count ? _lyrics.Lines[i + 1].Text : "";
        }
    }

    private double LineProgress(double now)
    {
        var line = _lyrics.CurrentLine;
        if (line == null) return 0;
        double pos = _smoothPosition();
        double next = _lyrics.NextLineStart ?? line.Words[^1].EndTime;
        double span = Math.Max(0.05, next - line.StartTime);
        return Math.Clamp((pos - line.StartTime) / span, 0, 1);
    }

    /// <summary>Word x-centres for a centred layout at the given size.</summary>
    private List<(LyricWord Word, double X, double Width)> LayoutWords(double width, double fontSize, double bigFontSize, int bigIndex)
    {
        var line = _lyrics.CurrentLine!;
        var measured = new List<(LyricWord, double, double)>();
        double total = 0;
        const double gap = 10;
        for (int i = 0; i < line.Words.Count; i++)
        {
            double fs = i == bigIndex ? bigFontSize : fontSize;
            var ft = Draw.Text(line.Words[i].Text, fs, Rgb.White);
            measured.Add((line.Words[i], 0, ft.Width));
            total += ft.Width + (i > 0 ? gap : 0);
        }
        double x = (width - total) / 2;
        var result = new List<(LyricWord, double, double)>();
        for (int i = 0; i < measured.Count; i++)
        {
            var (word, _, w) = measured[i];
            result.Add((word, x + w / 2, w));
            x += w + gap;
        }
        return result;
    }

    private void DrawWord(DrawingContext ctx, string text, Point center, double size, Rgb color, bool bold = false)
    {
        var ft = Draw.Text(text, size, color, bold);
        ctx.DrawText(ft, new Point(center.X - ft.Width / 2, center.Y - ft.Height / 2));
    }

    // MARK: - Constellation: words as stars joined by lines.

    private void DrawConstellation(DrawingContext ctx, LyraSettings s, Size size, double now)
    {
        var line = _lyrics.CurrentLine!;
        int current = _lyrics.CurrentWordIndex;
        double available = size.Width - 32;
        double gap = 34;
        var widths = line.Words.Select(w => w.Text.Length * 8.5 + 8).ToList();
        double totalWidth = widths.Sum() + gap * (line.Words.Count - 1);
        double scale = totalWidth > available ? available / totalWidth : 1.0;

        var points = new List<Point>();
        double x = (size.Width - totalWidth * scale) / 2;
        for (int i = 0; i < line.Words.Count; i++)
        {
            long seed = (long)(line.StartTime * 1000) + i * 7919L;
            double jitter = (seed * 2654435761L % 1000 / 1000.0 - 0.5) * 90;
            double cx = x + widths[i] * scale / 2;
            double cy = size.Height / 2 + jitter * (i == current ? 0.25 : 1.0);
            points.Add(new Point(cx, cy));
            x += (widths[i] + gap) * scale;
        }

        Draw.Polyline(ctx, points, Draw.Pen(Rgb.White.WithAlpha(0.25), 1));
        for (int i = 0; i < line.Words.Count; i++)
        {
            bool isCurrent = i == current;
            bool sung = current >= 0 && i < current;
            double starR = isCurrent ? 5 : 2.5;
            var starColor = isCurrent ? Accent : Rgb.White;
            if (isCurrent)
                ctx.DrawEllipse(Draw.Brush(Accent.WithAlpha(0.22)), null, points[i], 16, 16);
            ctx.DrawEllipse(Draw.Brush(starColor.WithAlpha(isCurrent ? 1 : sung ? 0.8 : 0.45)), null, points[i], starR, starR);
            var color = isCurrent ? Rgb.White : Rgb.White.WithAlpha(sung ? 0.75 : 0.4);
            DrawWord(ctx, line.Words[i].Text, new Point(points[i].X, points[i].Y - 30),
                (isCurrent ? 34 : 20) * scale, color, bold: isCurrent);
        }
        if (NextLineText.Length > 0)
            Draw.TextCentered(ctx, NextLineText, new Point(size.Width / 2, size.Height - 18), 15, Rgb.White.WithAlpha(0.3));
    }

    // MARK: - Karaoke: current word fills with the accent as it is sung.

    private void DrawKaraoke(DrawingContext ctx, LyraSettings s, Size size, double now)
    {
        int current = _lyrics.CurrentWordIndex;
        var layout = LayoutWords(size.Width, 22, 32, current);
        double cy = size.Height / 2;
        for (int i = 0; i < layout.Count; i++)
        {
            var (word, x, w) = layout[i];
            double fontSize = i == current ? 32 : 22;
            if (i < current)
            {
                DrawWord(ctx, word.Text, new Point(x, cy), fontSize, Accent, bold: true);
            }
            else if (i == current)
            {
                DrawWord(ctx, word.Text, new Point(x, cy), fontSize, Rgb.White.WithAlpha(0.35), bold: true);
                var clip = new Rect(x - w / 2, cy - 24, w * _lyrics.CurrentWordProgress, 48);
                using (ctx.PushClip(clip))
                    DrawWord(ctx, word.Text, new Point(x, cy), fontSize, Accent, bold: true);
            }
            else
            {
                DrawWord(ctx, word.Text, new Point(x, cy), fontSize, Rgb.White.WithAlpha(0.5));
            }
        }
        if (NextLineText.Length > 0)
            Draw.TextCentered(ctx, NextLineText, new Point(size.Width / 2, cy + 56), 16, Rgb.White.WithAlpha(0.35));
    }

    // MARK: - Fade: whole line fades in, current word highlighted.

    private void DrawFade(DrawingContext ctx, LyraSettings s, Size size, double now)
    {
        var line = _lyrics.CurrentLine!;
        double pos = _smoothPosition();
        double fade = Math.Clamp((pos - line.StartTime) / (s.AnimationSpeed.TransitionDuration() * 2), 0, 1);
        int current = _lyrics.CurrentWordIndex;
        var layout = LayoutWords(size.Width, 24, 28, current);
        double cy = size.Height / 2;
        for (int i = 0; i < layout.Count; i++)
        {
            var (word, x, _) = layout[i];
            var color = i == current ? Accent : Rgb.White;
            double alpha = fade * (i == current ? 1 : 0.75);
            DrawWord(ctx, word.Text, new Point(x, cy), i == current ? 28 : 24, color.WithAlpha(alpha), bold: i == current);
        }
        if (NextLineText.Length > 0)
            Draw.TextCentered(ctx, NextLineText, new Point(size.Width / 2, cy + 52), 15, Rgb.White.WithAlpha(0.3 * fade));
    }

    // MARK: - Typewriter: letters appear as the line is sung.

    private void DrawTypewriter(DrawingContext ctx, LyraSettings s, Size size, double now)
    {
        var line = _lyrics.CurrentLine!;
        string full = line.Text;
        double progress = LineProgress(now);
        int reveal = (int)Math.Round(progress * full.Length);
        string shown = full[..Math.Clamp(reveal, 0, full.Length)];
        double cy = size.Height / 2;
        var ft = Draw.Text(shown, 26, Rgb.White);
        double x = (size.Width - Draw.Text(full, 26, Rgb.White).Width) / 2;
        ctx.DrawText(ft, new Point(x, cy - ft.Height / 2));
        if ((now * 1.6) % 1 < 0.6)
            DrawWord(ctx, "▍", new Point(x + ft.Width + 10, cy), 26, Accent);
    }

    // MARK: - Bounce: words spring up as they are sung.

    private void DrawBounce(DrawingContext ctx, LyraSettings s, Size size, double now)
    {
        if (_bounceLine != _lyrics.CurrentLineIndex)
        {
            _bounce.Clear();
            _bounceLine = _lyrics.CurrentLineIndex;
            _lastRender = now;
        }
        double dt = Math.Clamp(now - _lastRender, 0, 0.05);
        _lastRender = now;
        int current = _lyrics.CurrentWordIndex;
        var layout = LayoutWords(size.Width, 24, 30, current);
        double cy = size.Height / 2;
        const double k = 97, c = 10.8; // spring stiffness / damping (mirrors macOS)
        for (int i = 0; i < layout.Count; i++)
        {
            var (word, x, _) = layout[i];
            double target = i == current ? -14 : i < current ? -3 : 0;
            var (offset, velocity) = _bounce.GetValueOrDefault(i, (0, 0));
            double force = -k * (offset - target) - c * velocity;
            velocity += force * dt;
            offset += velocity * dt;
            _bounce[i] = (offset, velocity);
            var color = i == current ? Accent : Rgb.White.WithAlpha(i < current ? 0.85 : 0.5);
            if (i == current)
                DrawWord(ctx, word.Text, new Point(x, cy + offset), 30, Accent.WithAlpha(0.25), bold: true);
            DrawWord(ctx, word.Text, new Point(x, cy + offset), i == current ? 30 : 24, color, bold: i == current);
        }
    }

    // MARK: - Ticker: line scrolls across a centre marker.

    private void DrawTicker(DrawingContext ctx, LyraSettings s, Size size, double now)
    {
        var line = _lyrics.CurrentLine!;
        string full = line.Text;
        var ft = Draw.Text(full, 24, Rgb.White);
        double progress = LineProgress(now);
        double cy = size.Height / 2;
        double x = size.Width / 2 - progress * ft.Width;
        ctx.DrawText(ft, new Point(x, cy - ft.Height / 2));
        var pen = Draw.Pen(Accent, 2);
        ctx.DrawLine(pen, new Point(size.Width / 2, cy - 26), new Point(size.Width / 2, cy + 26));
        Draw.TextCentered(ctx, "▾", new Point(size.Width / 2, cy - 34), 14, Accent);
        if (NextLineText.Length > 0)
            Draw.TextCentered(ctx, NextLineText, new Point(size.Width / 2, cy + 52), 15, Rgb.White.WithAlpha(0.3));
    }
}
