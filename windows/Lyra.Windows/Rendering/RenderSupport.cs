using System.Diagnostics;
using Avalonia;
using Avalonia.Media;
using Lyra.Windows.Audio;
using Lyra.Windows.Core;

namespace Lyra.Windows.Rendering;

/// <summary>Monotonic clock (seconds) shared by all renderers.</summary>
public static class RenderClock
{
    private static readonly Stopwatch Watch = Stopwatch.StartNew();
    public static double Now => Watch.Elapsed.TotalSeconds;
}

/// <summary>
/// Level source for visualizers: live spectrum when music sync is on and
/// audio is flowing, otherwise a gentle idle wave (mirrors macOS).
/// </summary>
public static class VisualizerLevel
{
    public static double Level(int index, int count, double now, AudioLevelMonitor audio, LyraSettings settings)
    {
        if (settings.AnimationMode == AnimationMode.None) return 0.35;
        if (settings.AnimationMode == AnimationMode.MusicSync && audio.IsActive && audio.Bands.Length > 0)
        {
            int band = Math.Min(audio.Bands.Length - 1,
                (int)Math.Round((double)index / Math.Max(1, count - 1) * (audio.Bands.Length - 1)));
            return Math.Clamp(audio.Bands[band], 0, 1);
        }
        double t = now * settings.AnimationSpeed.TimeScale();
        double phase = (double)index / Math.Max(1, count) * Math.PI * 2;
        return 0.5 + 0.5 * Math.Sin(t * 1.6 + phase);
    }

    public static double AverageLevel(double now, AudioLevelMonitor audio, LyraSettings settings)
    {
        if (settings.AnimationMode == AnimationMode.MusicSync && audio.IsActive && audio.Bands.Length > 0)
            return Math.Clamp(audio.Bands.Average(), 0, 1);
        if (settings.AnimationMode == AnimationMode.None) return 0.35;
        return 0.5 + 0.3 * Math.Sin(now * settings.AnimationSpeed.TimeScale() * 1.2);
    }
}

/// <summary>Small drawing helpers over Avalonia's DrawingContext.</summary>
public static class Draw
{
    public static Avalonia.Media.Color ToColor(Rgb rgb) => Avalonia.Media.Color.FromArgb(
        (byte)Math.Round(Math.Clamp(rgb.A, 0, 1) * 255), rgb.R, rgb.G, rgb.B);

    public static SolidColorBrush Brush(Rgb rgb) => new(ToColor(rgb));

    public static SolidColorBrush White(double alpha) => new(Avalonia.Media.Color.FromArgb(
        (byte)Math.Round(Math.Clamp(alpha, 0, 1) * 255), 255, 255, 255));

    public static Pen Pen(Rgb rgb, double thickness) => new(Brush(rgb), thickness);

    public static FontFamily Face(string name = "Segoe UI") => new(name);

    public static FormattedText Text(string text, double size, Rgb color, bool bold = false)
        => new(text, System.Globalization.CultureInfo.CurrentCulture, FlowDirection.LeftToRight,
            new Typeface(Face(), FontStyle.Normal, bold ? FontWeight.Bold : FontWeight.Normal),
            size, Brush(color));

    public static void TextCentered(DrawingContext ctx, string text, Point center, double size, Rgb color, bool bold = false)
    {
        var ft = Text(text, size, color, bold);
        ctx.DrawText(ft, new Point(center.X - ft.Width / 2, center.Y - ft.Height / 2));
    }

    public static void Polyline(DrawingContext ctx, IReadOnlyList<Point> points, IPen pen, bool close = false)
    {
        if (points.Count < 2) return;
        var geo = new StreamGeometry();
        using (var c = geo.Open())
        {
            c.BeginFigure(points[0], false);
            for (int i = 1; i < points.Count; i++) c.LineTo(points[i]);
            c.EndFigure(close);
        }
        ctx.DrawGeometry(null, pen, geo);
    }

    public static void Arc(DrawingContext ctx, Point center, double radius, double startDeg, double sweepDeg, IPen pen)
    {
        double start = startDeg * Math.PI / 180;
        double end = (startDeg + sweepDeg) * Math.PI / 180;
        var p0 = new Point(center.X + Math.Cos(start) * radius, center.Y + Math.Sin(start) * radius);
        var p1 = new Point(center.X + Math.Cos(end) * radius, center.Y + Math.Sin(end) * radius);
        var geo = new StreamGeometry();
        using (var c = geo.Open())
        {
            c.BeginFigure(p0, false);
            c.ArcTo(p1, new Size(radius, radius), 0, Math.Abs(sweepDeg) > 180, SweepDirection.Clockwise);
            c.EndFigure(false);
        }
        ctx.DrawGeometry(null, pen, geo);
    }

    public static Rgb Accent(IReadOnlyList<Rgb> accents, int i)
        => accents.Count == 0 ? new Rgb(120, 130, 255) : accents[Math.Min(i, accents.Count - 1)];
}
