namespace Lyra.Windows.Core;

/// <summary>
/// Platform-agnostic RGB colour (0..255 channels, alpha 0..1) so the
/// colour logic can be unit-tested without a UI framework.
/// </summary>
public readonly record struct Rgb(byte R, byte G, byte B, double A = 1.0)
{
    public static Rgb White => new(255, 255, 255);

    public Rgb WithAlpha(double alpha) => this with { A = Math.Clamp(alpha, 0, 1) };

    /// <summary>Linear blend toward <paramref name="other"/> by t (0..1).</summary>
    public Rgb Blend(Rgb other, double t)
    {
        t = Math.Clamp(t, 0, 1);
        return new Rgb(
            (byte)Math.Round(R + (other.R - R) * t),
            (byte)Math.Round(G + (other.G - G) * t),
            (byte)Math.Round(B + (other.B - B) * t),
            A + (other.A - A) * t);
    }

    /// <summary>Three-stop mix: 0 → a, 0.5 → b, 1 → c.</summary>
    public static Rgb Mix3(Rgb a, Rgb b, Rgb c, double t)
    {
        t = Math.Clamp(t, 0, 1);
        return t < 0.5 ? a.Blend(b, t * 2) : b.Blend(c, (t - 0.5) * 2);
    }

    /// <summary>HSV → RGB (h, s, v all 0..1).</summary>
    public static Rgb FromHsv(double h, double s, double v, double alpha = 1.0)
    {
        h = h - Math.Floor(h);
        double c = v * s;
        double x = c * (1 - Math.Abs(h * 6 % 2 - 1));
        double m = v - c;
        (double r, double g, double b) = (h * 6) switch
        {
            < 1 => (c, x, 0.0),
            < 2 => (x, c, 0.0),
            < 3 => (0.0, c, x),
            < 4 => (0.0, x, c),
            < 5 => (x, 0.0, c),
            _ => (c, 0.0, x),
        };
        return new Rgb(
            (byte)Math.Round((r + m) * 255),
            (byte)Math.Round((g + m) * 255),
            (byte)Math.Round((b + m) * 255),
            alpha);
    }
}

/// <summary>Colour resolution for every visualizer, per the colour-mode setting.</summary>
public static class VisualizerPalette
{
    public static Rgb Color(
        VisualizerColorMode mode, int index, int count, double level, double now,
        Rgb accent, Rgb accent2, Rgb accent3)
    {
        double fraction = count > 1 ? (double)index / (count - 1) : 0;
        double l = Math.Clamp(level, 0, 1);
        return mode switch
        {
            VisualizerColorMode.Mono => Rgb.White.WithAlpha(0.3 + 0.7 * l),
            VisualizerColorMode.Album => Rgb.Mix3(accent, accent2, accent3, fraction)
                .WithAlpha(0.45 + 0.55 * l),
            // Colour travels with intensity: quiet = accent2, loud = accent.
            VisualizerColorMode.Gradient => Rgb.Mix3(accent2, accent, accent3, l)
                .WithAlpha(0.5 + 0.5 * l),
            VisualizerColorMode.Rainbow => Rgb.FromHsv(fraction + now * 0.03, 0.75, 1.0)
                .WithAlpha(0.4 + 0.6 * l),
            _ => Rgb.White,
        };
    }
}
