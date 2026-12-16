using Avalonia;
using Avalonia.Controls;
using Avalonia.Media;
using Lyra.Windows.Audio;
using Lyra.Windows.Core;

namespace Lyra.Windows.Rendering;

/// <summary>
/// All 10 glow/ambience effects as a full-window overlay, ported from the
/// macOS GlowEffectView with the same layer constants and perimeter math.
/// </summary>
public sealed class GlowControl : Control
{
    private readonly AudioLevelMonitor _audio;
    private readonly Func<LyraSettings> _settings;
    private readonly Func<IReadOnlyList<Rgb>> _accents;

    public GlowControl(AudioLevelMonitor audio, Func<LyraSettings> settings, Func<IReadOnlyList<Rgb>> accents)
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
        if (!s.EdgeGlowEnabled) return;
        double now = RenderClock.Now;
        double t = now * s.AnimationSpeed.TimeScale();
        var bounds = new Rect(0, 0, Bounds.Width, Bounds.Height);
        double beat = _audio.BeatPulse;

        switch (s.GlowEffect)
        {
            case GlowEffect.EdgeGlow: DrawEdgeGlow(ctx, s, bounds, beatPulse: 0); break;
            case GlowEffect.Ambience: DrawAmbience(ctx, s, bounds, t); break;
            case GlowEffect.BeatGlow: DrawEdgeGlow(ctx, s, bounds, beatPulse: beat, beatLayers: true); break;
            case GlowEffect.GradientFlow: DrawGradientFlow(ctx, s, bounds, t); break;
            case GlowEffect.Rainbow: DrawRainbow(ctx, s, bounds, t); break;
            case GlowEffect.Aurora: DrawAurora(ctx, s, bounds, t, beat); break;
            case GlowEffect.Starlight: DrawStarlight(ctx, s, bounds, t); break;
            case GlowEffect.PulseRings: DrawPulseRings(ctx, s, bounds, t, beat); break;
            case GlowEffect.Meteor: DrawMeteor(ctx, s, bounds, t); break;
            case GlowEffect.Fireflies: DrawFireflies(ctx, s, bounds, t, beat); break;
        }
    }

    private Rgb Accent(int i) => Draw.Accent(_accents(), i);

    private static Rect Inset(Rect r, double d) => new(r.X + d, r.Y + d, r.Width - 2 * d, r.Height - 2 * d);

    private static void StrokeRounded(DrawingContext ctx, Rect rect, double radius, Rgb color, double thickness)
        => ctx.DrawRectangle(null, Draw.Pen(color, thickness), rect, radius, radius);

    // MARK: - Edge Glow / Beat Glow (layered rounded-rect strokes).

    private void DrawEdgeGlow(DrawingContext ctx, LyraSettings s, Rect bounds, double beatPulse, bool beatLayers = false)
    {
        double pulse = 1 + beatPulse * 0.9;
        var layers = beatLayers
            ? new[] { (34.0, 0.06), (22.0, 0.10), (12.0, 0.16), (6.0, 0.30), (2.0, 0.75) }
            : new[] { (30.0, 0.05), (20.0, 0.08), (12.0, 0.13), (6.0, 0.25), (2.0, 0.65) };
        var rect = Inset(bounds, 4);
        for (int i = 0; i < layers.Length; i++)
        {
            var (width, alpha) = layers[i];
            var color = Accent(Math.Min(i, s.GradientColorCount > 1 ? 1 : 0));
            double a = Math.Min(1, alpha * s.GlowIntensity * pulse);
            StrokeRounded(ctx, rect, 28, color.WithAlpha(a), width);
        }
    }

    // MARK: - Ambience Light (radial washes + soft edge).

    private void DrawAmbience(DrawingContext ctx, LyraSettings s, Rect bounds, double t)
    {
        double breathe = s.AnimationMode switch
        {
            AnimationMode.MusicSync => 0.55 + 0.45 * Math.Clamp(_audio.Rms * 1.6, 0, 1) + _audio.BeatPulse * 0.25,
            AnimationMode.Idle => 0.65 + 0.2 * Math.Sin(t * 0.7),
            AnimationMode.None => 0.8,
            _ => 0.7 + 0.3 * Math.Sin(t * 0.9),
        };
        var centers = new[]
        {
            new Point(bounds.Width * 0.15, bounds.Height * 0.2),
            new Point(bounds.Width * 0.85, bounds.Height * 0.25),
            new Point(bounds.Width * 0.5, bounds.Height * 0.85),
            new Point(bounds.Width * 0.3, bounds.Height * 0.6),
            new Point(bounds.Width * 0.75, bounds.Height * 0.65),
        };
        for (int i = 0; i < centers.Length; i++)
        {
            var color = Accent(i % 3);
            double radius = Math.Max(bounds.Width, bounds.Height) * 0.45;
            var brush = new RadialGradientBrush
            {
                Center = new RelativePoint(0.5, 0.5, RelativeUnit.Relative),
                GradientOrigin = new RelativePoint(0.5, 0.5, RelativeUnit.Relative),
                GradientStops =
                {
                    new GradientStop(Draw.ToColor(color.WithAlpha(0.16 * s.GlowIntensity * breathe)), 0),
                    new GradientStop(Draw.ToColor(color.WithAlpha(0)), 1),
                },
            };
            ctx.DrawEllipse(brush, null, centers[i], radius, radius);
        }
        StrokeRounded(ctx, Inset(bounds, 4), 28, Accent(0).WithAlpha(0.35 * s.GlowIntensity * breathe), 10);
        StrokeRounded(ctx, Inset(bounds, 4), 28, Accent(0).WithAlpha(0.55 * s.GlowIntensity * breathe), 2);
    }

    // MARK: - Gradient Flow (rotating conic-ish gradient edge).

    private void DrawGradientFlow(DrawingContext ctx, LyraSettings s, Rect bounds, double t)
    {
        double phase = (t / 12.0) % 1.0;
        var p0 = new RelativePoint(phase, 0, RelativeUnit.Relative);
        var p1 = new RelativePoint(1 - phase, 1, RelativeUnit.Relative);
        var brush = new LinearGradientBrush
        {
            StartPoint = p0,
            EndPoint = p1,
            GradientStops =
            {
                new GradientStop(Draw.ToColor(Accent(0).WithAlpha(0.55 * s.GlowIntensity)), 0),
                new GradientStop(Draw.ToColor(Accent(1).WithAlpha(0.55 * s.GlowIntensity)), 0.5),
                new GradientStop(Draw.ToColor(Accent(2).WithAlpha(0.55 * s.GlowIntensity)), 1),
            },
        };
        var rect = Inset(bounds, 4);
        ctx.DrawRectangle(null, new Pen(brush, 18), rect, 28, 28);
        ctx.DrawRectangle(null, new Pen(brush, 2.5), rect, 28, 28);
    }

    // MARK: - Rainbow (hue-cycling edge).

    private void DrawRainbow(DrawingContext ctx, LyraSettings s, Rect bounds, double t)
    {
        double hue = (t / 20.0) % 1.0;
        var layers = new[] { (26.0, 0.08), (16.0, 0.14), (9.0, 0.22), (4.0, 0.38), (2.0, 0.7) };
        var rect = Inset(bounds, 4);
        for (int i = 0; i < layers.Length; i++)
        {
            var (width, alpha) = layers[i];
            var color = Rgb.FromHsv(hue + i * 0.08, 0.8, 1.0);
            StrokeRounded(ctx, rect, 28, color.WithAlpha(Math.Min(1, alpha * s.GlowIntensity * 1.4)), width);
        }
    }

    // MARK: - Aurora (top ribbons).

    private void DrawAurora(DrawingContext ctx, LyraSettings s, Rect bounds, double t, double beat)
    {
        var ribbons = new[]
        {
            (YBase: 0.16, Phase: 0.0, Speed: 0.3, Alpha: 0.30),
            (YBase: 0.26, Phase: 2.1, Speed: 0.45, Alpha: 0.24),
            (YBase: 0.36, Phase: 4.2, Speed: 0.6, Alpha: 0.16),
        };
        double swell = 0.7 + 0.3 * beat;
        foreach (var ribbon in ribbons)
        {
            var points = new List<Point>();
            const int count = 40;
            for (int i = 0; i < count; i++)
            {
                double x = bounds.Width * i / (count - 1);
                double y = bounds.Height * ribbon.YBase
                    + Math.Sin(t * ribbon.Speed + ribbon.Phase + i * 0.3) * bounds.Height * 0.05 * swell;
                points.Add(new Point(x, y));
            }
            Draw.Polyline(ctx, points, Draw.Pen(Accent(0).WithAlpha(ribbon.Alpha * s.GlowIntensity * 0.4), 46));
            Draw.Polyline(ctx, points, Draw.Pen(Accent(0).WithAlpha(ribbon.Alpha * s.GlowIntensity), 4));
        }
    }

    // MARK: - Starlight (twinkling stars along the perimeter).

    private void DrawStarlight(DrawingContext ctx, LyraSettings s, Rect bounds, double t)
    {
        var rect = Inset(bounds, 10);
        var rd = new RectD(rect.X, rect.Y, rect.Width, rect.Height);
        double perimeter = PerimeterMath.PerimeterLength(rd, 24);
        const int count = 90;
        for (int i = 0; i < count; i++)
        {
            double frac = i * 0.61803398875 % 1.0;
            double d = frac * perimeter;
            var p = PerimeterMath.PerimeterPoint(rd, 24, d);
            double jitter = ((i * 2654435761L % 1000) / 1000.0 - 0.5) * 14;
            double twinkle = 0.5 + 0.5 * Math.Sin(t * (0.9 + frac * 2.2) + i * 2.39);
            double alpha = (0.2 + 0.8 * twinkle) * s.GlowIntensity;
            double r = 1.2 + frac * 1.6;
            var color = i % 4 == 0 ? Accent(0) : Rgb.White;
            var pt = new Point(p.X + jitter, p.Y + jitter * 0.6);
            ctx.DrawEllipse(Draw.Brush(color.WithAlpha(alpha)), null, pt, r, r);
            if (twinkle > 0.82)
            {
                var pen = Draw.Pen(color.WithAlpha(alpha * 0.5), 1);
                ctx.DrawLine(pen, new Point(pt.X - r * 3, pt.Y), new Point(pt.X + r * 3, pt.Y));
                ctx.DrawLine(pen, new Point(pt.X, pt.Y - r * 3), new Point(pt.X, pt.Y + r * 3));
            }
        }
    }

    // MARK: - Pulse Rings (expanding eased rings).

    private void DrawPulseRings(DrawingContext ctx, LyraSettings s, Rect bounds, double t, double beat)
    {
        var center = new Point(bounds.Width / 2, bounds.Height / 2);
        double maxR = Math.Max(bounds.Width, bounds.Height) * 0.55;
        for (int i = 0; i < 3; i++)
        {
            double p = ((t / 2.4) + i / 3.0) % 1.0;
            double eased = 1 - (1 - p) * (1 - p);
            double radius = eased * maxR;
            double alpha = (1 - p) * (0.10 + 0.30 * beat) * s.GlowIntensity * 2;
            ctx.DrawEllipse(null, Draw.Pen(Accent(0).WithAlpha(Math.Min(1, alpha)), 2.5), center, radius, radius);
        }
    }

    // MARK: - Meteor (comets racing the perimeter).

    private void DrawMeteor(DrawingContext ctx, LyraSettings s, Rect bounds, double t)
    {
        var rect = Inset(bounds, 6);
        var rd = new RectD(rect.X, rect.Y, rect.Width, rect.Height);
        double perimeter = PerimeterMath.PerimeterLength(rd, 28);
        if (perimeter <= 0) return;
        foreach (double offset in new[] { 0.0, 0.5 })
        {
            double head = ((t * 0.16 + offset) % 1.0) * perimeter;
            double trail = perimeter * 0.22;
            const int segments = 42;
            Point? prev = null;
            for (int i = 0; i <= segments; i++)
            {
                double f = (double)i / segments;
                var p = PerimeterMath.PerimeterPoint(rd, 28, head - f * trail);
                var pt = new Point(p.X, p.Y);
                if (prev != null)
                {
                    double alpha = Math.Pow(1 - f, 1.8) * 0.95 * s.GlowIntensity;
                    double width = 5.5 * (1 - f) + 1.2;
                    ctx.DrawLine(Draw.Pen(Accent(0).WithAlpha(Math.Min(1, alpha)), width), prev.Value, pt);
                }
                prev = pt;
            }
            var headP = PerimeterMath.PerimeterPoint(rd, 28, head);
            ctx.DrawEllipse(Draw.Brush(Accent(0).WithAlpha(0.25 * s.GlowIntensity)), null,
                new Point(headP.X, headP.Y), 14, 14);
            ctx.DrawEllipse(Draw.White(Math.Min(1, 0.95 * s.GlowIntensity)), null,
                new Point(headP.X, headP.Y), 4.5, 4.5);
        }
    }

    // MARK: - Fireflies (drifting glowing motes).

    private void DrawFireflies(DrawingContext ctx, LyraSettings s, Rect bounds, double t, double beat)
    {
        const int count = 42;
        double beatBoost = 1 + beat * 0.7;
        for (int i = 0; i < count; i++)
        {
            double sx = (i * 2654435761L % 1000) / 1000.0;
            double sy = (i * 2246822519L % 1000) / 1000.0;
            double x = (sx + 0.04 * Math.Sin(t * (0.2 + sx * 0.3) + i)) * bounds.Width;
            double y = (sy + 0.05 * Math.Cos(t * (0.15 + sy * 0.25) + i * 1.3)) * bounds.Height;
            double pulse = 0.5 + 0.5 * Math.Sin(t * (0.6 + sx * 1.4) + i * 2.1);
            double alpha = (0.15 + 0.7 * pulse) * s.GlowIntensity * beatBoost;
            double r = 1.6 + pulse * 2.2;
            var color = i % 3 == 0 ? Accent(0) : new Rgb(255, 220, 130);
            ctx.DrawEllipse(Draw.Brush(color.WithAlpha(Math.Min(1, alpha * 0.25))), null, new Point(x, y), r * 3.2, r * 3.2);
            ctx.DrawEllipse(Draw.Brush(color.WithAlpha(Math.Min(1, alpha))), null, new Point(x, y), r, r);
        }
    }
}
