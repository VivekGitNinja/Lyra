using Avalonia;
using Avalonia.Controls;
using Avalonia.Media;
using Lyra.Windows.Audio;
using Lyra.Windows.Core;

namespace Lyra.Windows.Rendering;

/// <summary>
/// All 10 visualizers in one custom control, ported from the macOS
/// VisualizerView with the same geometry constants.
/// </summary>
public sealed class VisualizerControl : Control
{
    private readonly AudioLevelMonitor _audio;
    private readonly Func<LyraSettings> _settings;
    private readonly Func<IReadOnlyList<Rgb>> _accents;
    private readonly PeakStore _peaks = new();
    private readonly PeakStore _vuPeaks = new();

    public VisualizerControl(AudioLevelMonitor audio, Func<LyraSettings> settings, Func<IReadOnlyList<Rgb>> accents)
    {
        _audio = audio;
        _settings = settings;
        _accents = accents;
        IsHitTestVisible = false;
    }

    public override void Render(DrawingContext ctx)
    {
        base.Render(ctx);
        var s = _settings();
        if (!s.ShowVisualizer) return;
        double now = RenderClock.Now;
        var size = Bounds.Size;
        var center = new Point(size.Width / 2, size.Height / 2);
        double r = Math.Min(size.Width, size.Height) / 2;

        switch (s.VisualizerStyle)
        {
            case VisualizerStyle.Radial: DrawRadial(ctx, s, center, r, now); break;
            case VisualizerStyle.Bars: DrawBars(ctx, s, size, now, mirror: false); break;
            case VisualizerStyle.Wave: DrawWave(ctx, s, size, now); break;
            case VisualizerStyle.Circle: DrawCircle(ctx, s, center, r, now); break;
            case VisualizerStyle.Particles: DrawParticles(ctx, s, size, now); break;
            case VisualizerStyle.MirrorBars: DrawBars(ctx, s, size, now, mirror: true); break;
            case VisualizerStyle.SpectrumRing: DrawSpectrumRing(ctx, s, center, r, now); break;
            case VisualizerStyle.Aurora: DrawAurora(ctx, s, size, now); break;
            case VisualizerStyle.Starfield: DrawStarfield(ctx, s, size, now); break;
            case VisualizerStyle.VuArcs: DrawVuArcs(ctx, s, center, r, now); break;
        }
    }

    private Rgb ColorAt(LyraSettings s, int i, int count, double level, double now)
    {
        var a = _accents();
        return VisualizerPalette.Color(s.VisualizerColorMode, i, count, level, now,
            Draw.Accent(a, 0), Draw.Accent(a, 1), Draw.Accent(a, 2));
    }

    private double Level(LyraSettings s, int i, int count, double now)
        => VisualizerLevel.Level(i, count, now, _audio, s);

    // MARK: - Radial: 90 bars over a 300° arc (gap at the bottom).

    private void DrawRadial(DrawingContext ctx, LyraSettings s, Point center, double r, double now)
    {
        const int count = 90;
        double inner = r * 0.30;
        for (int i = 0; i < count; i++)
        {
            double level = Level(s, i, count, now);
            double angle = (-150 + 300.0 * i / (count - 1) - 90) * Math.PI / 180;
            double outer = inner + 6 + level * r * 0.55;
            var p0 = new Point(center.X + Math.Cos(angle) * inner, center.Y + Math.Sin(angle) * inner);
            var p1 = new Point(center.X + Math.Cos(angle) * outer, center.Y + Math.Sin(angle) * outer);
            ctx.DrawLine(Draw.Pen(ColorAt(s, i, count, level, now), 2.2), p0, p1);
        }
    }

    // MARK: - Bars / Mirror Bars with falling peak caps.

    private void DrawBars(DrawingContext ctx, LyraSettings s, Size size, double now, bool mirror)
    {
        const int count = 48;
        double gap = 4;
        double barWidth = (size.Width - gap * (count - 1)) / count;
        var levels = new double[count];
        for (int i = 0; i < count; i++) levels[i] = Level(s, i, count, now);
        var peaks = _peaks.Update(levels, now);

        for (int i = 0; i < count; i++)
        {
            double x = i * (barWidth + gap);
            var color = ColorAt(s, i, count, levels[i], now);
            if (mirror)
            {
                double h = Math.Max(2, levels[i] * size.Height * 0.42);
                double mid = size.Height / 2;
                ctx.DrawRectangle(Draw.Brush(color), null, new Rect(x, mid - h, barWidth, h * 2), 2, 2);
                double peakOffset = Math.Max(2, peaks[i] * size.Height * 0.42);
                ctx.DrawRectangle(Draw.White(0.9), null, new Rect(x, mid - peakOffset - 2, barWidth, 2), 1, 1);
                ctx.DrawRectangle(Draw.White(0.9), null, new Rect(x, mid + peakOffset, barWidth, 2), 1, 1);
            }
            else
            {
                double h = Math.Max(2, levels[i] * size.Height * 0.85);
                ctx.DrawRectangle(Draw.Brush(color), null, new Rect(x, size.Height - h, barWidth, h), 2, 2);
                double peakH = Math.Max(2, peaks[i] * size.Height * 0.85);
                ctx.DrawRectangle(Draw.White(0.9), null, new Rect(x, size.Height - peakH - 3, barWidth, 2), 1, 1);
            }
        }
    }

    // MARK: - Wave: 64-point glowing sine line with a ripple.

    private void DrawWave(DrawingContext ctx, LyraSettings s, Size size, double now)
    {
        const int count = 64;
        double t = now * s.AnimationSpeed.TimeScale();
        var points = new List<Point>();
        for (int i = 0; i < count; i++)
        {
            double level = Level(s, i, count, now);
            double x = size.Width * i / (count - 1);
            double ripple = Math.Sin(t * 2.2 + i * 0.4) * 0.12;
            double y = size.Height / 2 + (level - 0.5 + ripple) * size.Height * 0.8;
            points.Add(new Point(x, y));
        }
        var a = _accents();
        var accent = Draw.Accent(a, 0);
        Draw.Polyline(ctx, points, Draw.Pen(accent.WithAlpha(0.25), 10));
        Draw.Polyline(ctx, points, Draw.Pen(accent, 2.5));
    }

    // MARK: - Circle: 72 bars radiating from a centre dot.

    private void DrawCircle(DrawingContext ctx, LyraSettings s, Point center, double r, double now)
    {
        const int count = 72;
        double baseR = r * 0.22;
        for (int i = 0; i < count; i++)
        {
            double level = Level(s, i, count, now);
            double angle = 2 * Math.PI * i / count - Math.PI / 2;
            double outer = baseR + level * r * 0.62;
            var p0 = new Point(center.X + Math.Cos(angle) * baseR, center.Y + Math.Sin(angle) * baseR);
            var p1 = new Point(center.X + Math.Cos(angle) * outer, center.Y + Math.Sin(angle) * outer);
            ctx.DrawLine(Draw.Pen(ColorAt(s, i, count, level, now), 3), p0, p1);
        }
        double avg = VisualizerLevel.AverageLevel(now, _audio, s);
        double dotR = baseR * (0.5 + 0.5 * avg);
        ctx.DrawEllipse(Draw.White(0.9), null, center, dotR, dotR);
    }

    // MARK: - Particles: 64 orbiting dots that swell with level.

    private void DrawParticles(DrawingContext ctx, LyraSettings s, Size size, double now)
    {
        const int count = 64;
        var center = new Point(size.Width / 2, size.Height / 2);
        double r = Math.Min(size.Width, size.Height) / 2;
        double t = now * s.AnimationSpeed.TimeScale();
        for (int i = 0; i < count; i++)
        {
            double seed = (i * 2654435761L % 1000) / 1000.0;
            double level = Level(s, i, count, now);
            double angle = seed * Math.PI * 2 + t * (0.15 + seed * 0.35);
            double orbit = (0.25 + 0.65 * seed) * r * (0.7 + 0.3 * level);
            var p = new Point(center.X + Math.Cos(angle) * orbit, center.Y + Math.Sin(angle) * orbit * 0.85);
            double dotR = 1.5 + level * 5;
            var color = ColorAt(s, i, count, level, now);
            if (level > 0.55)
                ctx.DrawEllipse(Draw.Brush(color.WithAlpha(0.18)), null, p, dotR * 2.4, dotR * 2.4);
            ctx.DrawEllipse(Draw.Brush(color), null, p, dotR, dotR);
        }
    }

    // MARK: - Spectrum Ring: smoothed 96-point ring + peak dots.

    private void DrawSpectrumRing(DrawingContext ctx, LyraSettings s, Point center, double r, double now)
    {
        const int count = 96;
        var levels = new double[count];
        for (int i = 0; i < count; i++) levels[i] = Level(s, i, count, now);
        var peaks = _peaks.Update(levels, now);
        double baseR = r * 0.42;

        var points = new List<Point>();
        for (int i = 0; i < count; i++)
        {
            double smooth = (levels[(i + count - 1) % count] + 2 * levels[i] + levels[(i + 1) % count]) / 4;
            double angle = 2 * Math.PI * i / count - Math.PI / 2;
            double rad = baseR + smooth * r * 0.42;
            points.Add(new Point(center.X + Math.Cos(angle) * rad, center.Y + Math.Sin(angle) * rad));
        }
        var a = _accents();
        var accent = Draw.Accent(a, 0);
        Draw.Polyline(ctx, points, Draw.Pen(accent.WithAlpha(0.2), 8), close: true);
        Draw.Polyline(ctx, points, Draw.Pen(accent, 2.5), close: true);

        for (int i = 0; i < count; i += 2)
        {
            double angle = 2 * Math.PI * i / count - Math.PI / 2;
            double rad = baseR + peaks[i] * r * 0.42 + 6;
            var p = new Point(center.X + Math.Cos(angle) * rad, center.Y + Math.Sin(angle) * rad);
            ctx.DrawEllipse(Draw.White(0.85), null, p, 1.8, 1.8);
        }

        if (_audio.BeatPulse > 0.3)
        {
            double glowR = baseR * (1 + _audio.BeatPulse * 0.15);
            ctx.DrawEllipse(Draw.Brush(accent.WithAlpha(0.10 * _audio.BeatPulse)), null, center, glowR, glowR);
        }
    }

    // MARK: - Aurora: three drifting ribbons (lows/mids/highs).

    private void DrawAurora(DrawingContext ctx, LyraSettings s, Size size, double now)
    {
        double t = now * s.AnimationSpeed.TimeScale();
        (double Lo, double Hi, double Phase, double Speed, double YBase, double Alpha)[] ribbons =
        {
            (0, 12, 0.0, 0.35, 0.42, 0.55),
            (12, 30, 2.1, 0.55, 0.55, 0.45),
            (30, 48, 4.2, 0.8, 0.68, 0.35),
        };
        foreach (var ribbon in ribbons)
        {
            double energy = BandRangeAverage(ribbon.Lo, ribbon.Hi, s, now);
            var points = new List<Point>();
            const int count = 48;
            for (int i = 0; i < count; i++)
            {
                double x = size.Width * i / (count - 1);
                double y = size.Height * ribbon.YBase
                    + Math.Sin(t * ribbon.Speed + ribbon.Phase + i * 0.25) * size.Height * 0.06 * (0.4 + energy)
                    + Math.Sin(t * ribbon.Speed * 1.7 + i * 0.11) * size.Height * 0.03;
                points.Add(new Point(x, y));
            }
            var a = _accents();
            var accent = Draw.Accent(a, 0);
            Draw.Polyline(ctx, points, Draw.Pen(accent.WithAlpha(ribbon.Alpha * 0.3), 26));
            Draw.Polyline(ctx, points, Draw.Pen(accent.WithAlpha(ribbon.Alpha), 3));
        }
    }

    private double BandRangeAverage(double lo, double hi, LyraSettings s, double now)
    {
        if (s.AnimationMode == AnimationMode.MusicSync && _audio.IsActive && _audio.Bands.Length > 0)
        {
            int a = Math.Clamp((int)lo, 0, _audio.Bands.Length - 1);
            int b = Math.Clamp((int)hi, a + 1, _audio.Bands.Length);
            return _audio.Bands.Skip(a).Take(b - a).Average();
        }
        return 0.5 + 0.3 * Math.Sin(now * s.AnimationSpeed.TimeScale() * 0.9 + lo);
    }

    // MARK: - Starfield: 130 twinkling stars + shooting star on beats.

    private void DrawStarfield(DrawingContext ctx, LyraSettings s, Size size, double now)
    {
        const int count = 130;
        double t = now * s.AnimationSpeed.TimeScale();
        double avg = VisualizerLevel.AverageLevel(now, _audio, s);
        var a = _accents();
        var accent = Draw.Accent(a, 0);

        for (int i = 0; i < count; i++)
        {
            double frac = i * 0.61803398875 % 1.0;
            double x = frac * size.Width;
            double y = (i * 0.38196601125 % 1.0) * size.Height;
            double twinkle = 0.5 + 0.5 * Math.Sin(t * (0.8 + frac * 2.4) + i * 1.7);
            double brightness = (0.25 + 0.75 * twinkle) * (0.4 + 0.6 * avg);
            double starR = 0.8 + frac * 1.8 + avg * 0.8;
            var color = i % 5 == 0 ? accent : Rgb.White;
            ctx.DrawEllipse(Draw.Brush(color.WithAlpha(brightness)), null, new Point(x, y), starR, starR);
            if (brightness > 0.75)
            {
                double len = starR * 4;
                var pen = Draw.Pen(color.WithAlpha(brightness * 0.5), 1);
                ctx.DrawLine(pen, new Point(x - len, y), new Point(x + len, y));
                ctx.DrawLine(pen, new Point(x, y - len), new Point(x, y + len));
            }
        }

        if (_audio.BeatPulse > 0.55)
        {
            long bucket = (long)(now * 2);
            double sx = (bucket * 0.61803398875 % 1.0) * size.Width * 0.6;
            double sy = (bucket * 0.38196601125 % 1.0) * size.Height * 0.3;
            double progress = 1 - _audio.BeatPulse;
            var head = new Point(sx + progress * size.Width * 0.35, sy + progress * size.Height * 0.2);
            var tail = new Point(head.X - size.Width * 0.12, head.Y - size.Height * 0.07);
            Draw.Polyline(ctx, new[] { tail, head }, Draw.Pen(Rgb.White.WithAlpha(0.25), 5));
            Draw.Polyline(ctx, new[] { tail, head }, Draw.Pen(Rgb.White.WithAlpha(0.95), 1.6));
            ctx.DrawEllipse(Draw.White(0.95), null, head, 2.2, 2.2);
        }
    }

    // MARK: - VU Arcs: bass + treble needles with peak hold.

    private void DrawVuArcs(DrawingContext ctx, LyraSettings s, Point center, double r, double now)
    {
        double bass = BandRangeAverage(0, 16, s, now);
        double treble = BandRangeAverage(24, 48, s, now);
        var peaks = _vuPeaks.Update(new[] { bass, treble }, now);
        DrawVuArc(ctx, s, center, r * 0.78, bass, peaks[0], "BASS", now);
        DrawVuArc(ctx, s, center, r * 0.52, treble, peaks[1], "TREBLE", now);
    }

    private void DrawVuArc(DrawingContext ctx, LyraSettings s, Point center, double radius,
        double level, double peak, string label, double now)
    {
        const double startDeg = 150;
        const double sweepDeg = 240;
        var a = _accents();
        var accent = Draw.Accent(a, 0);

        Draw.Arc(ctx, center, radius, startDeg, sweepDeg, Draw.Pen(Rgb.White.WithAlpha(0.12), 5));
        Draw.Arc(ctx, center, radius, startDeg, sweepDeg * Math.Clamp(level, 0, 1), Draw.Pen(accent, 5));

        for (int i = 0; i <= 10; i++)
        {
            double ang = (startDeg + sweepDeg * i / 10.0) * Math.PI / 180;
            var p0 = new Point(center.X + Math.Cos(ang) * (radius - 8), center.Y + Math.Sin(ang) * (radius - 8));
            var p1 = new Point(center.X + Math.Cos(ang) * (radius + 8), center.Y + Math.Sin(ang) * (radius + 8));
            ctx.DrawLine(Draw.Pen(Rgb.White.WithAlpha(0.35), 1.5), p0, p1);
        }

        double peakAng = (startDeg + sweepDeg * Math.Clamp(peak, 0, 1)) * Math.PI / 180;
        var pk0 = new Point(center.X + Math.Cos(peakAng) * (radius - 12), center.Y + Math.Sin(peakAng) * (radius - 12));
        var pk1 = new Point(center.X + Math.Cos(peakAng) * (radius + 12), center.Y + Math.Sin(peakAng) * (radius + 12));
        ctx.DrawLine(Draw.Pen(Rgb.White, 2), pk0, pk1);

        double needleAng = (startDeg + sweepDeg * Math.Clamp(level, 0, 1)) * Math.PI / 180;
        var needle = new Point(center.X + Math.Cos(needleAng) * radius, center.Y + Math.Sin(needleAng) * radius);
        ctx.DrawLine(Draw.Pen(Rgb.White, 2), center, needle);
        ctx.DrawEllipse(Draw.White(0.95), null, center, 4, 4);

        var labelPos = new Point(center.X, center.Y + radius * 0.55);
        Draw.TextCentered(ctx, label, labelPos, 13, Rgb.White.WithAlpha(0.6), bold: true);
        Draw.TextCentered(ctx, $"{(int)Math.Round(level * 100)}%",
            new Point(center.X, center.Y + radius * 0.55 + 20), 12, accent);
    }
}
