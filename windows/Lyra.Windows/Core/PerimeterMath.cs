namespace Lyra.Windows.Core;

/// <summary>Simple 2D point (doubles) for testable geometry math.</summary>
public readonly record struct Vec(double X, double Y);

/// <summary>Simple rectangle (doubles) for testable geometry math.</summary>
public readonly record struct RectD(double X, double Y, double Width, double Height)
{
    public double MinX => X;
    public double MinY => Y;
    public double MaxX => X + Width;
    public double MaxY => Y + Height;
}

/// <summary>
/// Rounded-rectangle perimeter math, mirroring the macOS implementation
/// (used by the Meteor comet and Starlight edge stars).
/// </summary>
public static class PerimeterMath
{
    public static double PerimeterLength(RectD rect, double r)
    {
        r = ClampRadius(rect, r);
        return 2 * Math.Max(0, rect.Width - 2 * r)
             + 2 * Math.Max(0, rect.Height - 2 * r)
             + 2 * Math.PI * r;
    }

    private static double ClampRadius(RectD rect, double r)
        => Math.Clamp(r, 0, Math.Max(0, Math.Min(rect.Width, rect.Height) / 2));

    /// <summary>
    /// Point at distance <paramref name="d"/> along the rounded rectangle's
    /// perimeter (clockwise from the top-left corner's arc start).
    /// </summary>
    public static Vec PerimeterPoint(RectD rect, double r, double d)
    {
        r = ClampRadius(rect, r);
        double w = rect.Width, h = rect.Height;
        double straightW = Math.Max(0, w - 2 * r);
        double straightH = Math.Max(0, h - 2 * r);
        double arc = Math.PI / 2 * r;
        double perimeter = 2 * straightW + 2 * straightH + 4 * arc;
        if (perimeter <= 0) return new Vec(rect.MinX, rect.MinY);
        double dist = d % perimeter;
        if (dist < 0) dist += perimeter;

        // Top edge (left -> right)
        if (dist < straightW) return new Vec(rect.MinX + r + dist, rect.MinY);
        dist -= straightW;
        // Top-right arc
        if (dist < arc)
        {
            double a = -Math.PI / 2 + dist / r;
            return new Vec(rect.MaxX - r + Math.Cos(a) * r, rect.MinY + r + Math.Sin(a) * r);
        }
        dist -= arc;
        // Right edge
        if (dist < straightH) return new Vec(rect.MaxX, rect.MinY + r + dist);
        dist -= straightH;
        // Bottom-right arc
        if (dist < arc)
        {
            double a = dist / r;
            return new Vec(rect.MaxX - r + Math.Cos(a) * r, rect.MaxY - r + Math.Sin(a) * r);
        }
        dist -= arc;
        // Bottom edge (right -> left)
        if (dist < straightW) return new Vec(rect.MaxX - r - dist, rect.MaxY);
        dist -= straightW;
        // Bottom-left arc
        if (dist < arc)
        {
            double a = Math.PI / 2 + dist / r;
            return new Vec(rect.MinX + r + Math.Cos(a) * r, rect.MaxY - r + Math.Sin(a) * r);
        }
        dist -= arc;
        // Left edge
        if (dist < straightH) return new Vec(rect.MinX, rect.MaxY - r - dist);
        dist -= straightH;
        // Top-left arc
        double ta = Math.PI + dist / r;
        return new Vec(rect.MinX + r + Math.Cos(ta) * r, rect.MinY + r + Math.Sin(ta) * r);
    }
}

/// <summary>
/// Falling peak caps shared by the bar visualizers (audioMotion-style
/// peak hold), decayed by elapsed time.
/// </summary>
public sealed class PeakStore
{
    private double[] _peaks = Array.Empty<double>();
    private double _lastUpdate;

    public double[] Peaks => _peaks;

    public double[] Update(IReadOnlyList<double> levels, double now)
    {
        if (_peaks.Length != levels.Count)
        {
            _peaks = levels.ToArray();
            _lastUpdate = now;
            return _peaks;
        }
        double elapsed = Math.Max(0, now - _lastUpdate);
        _lastUpdate = now;
        double decay = elapsed * 0.55;
        for (int i = 0; i < levels.Count; i++)
            _peaks[i] = Math.Max(levels[i], _peaks[i] - decay);
        return _peaks;
    }
}
