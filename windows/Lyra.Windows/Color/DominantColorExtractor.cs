using Lyra.Windows.Core;

namespace Lyra.Windows.Color;

/// <summary>
/// Extracts dominant colours from raw BGRA pixels by quantising into
/// coarse buckets (48×48 sampling, bucket = channel / 32), averaging the
/// real pixels in each bucket, and skipping near-duplicates — mirrors the
/// macOS DominantColorExtractor. Pure and unit-testable.
/// </summary>
public static class DominantColorExtractor
{
    /// <param name="bgra">Pixel buffer, 4 bytes per pixel (B, G, R, A).</param>
    /// <param name="width">Image width in pixels.</param>
    /// <param name="height">Image height in pixels.</param>
    /// <param name="stride">Bytes per row.</param>
    /// <param name="count">Maximum colours to return (most dominant first).</param>
    public static List<Rgb> Extract(ReadOnlySpan<byte> bgra, int width, int height, int stride, int count = 3)
    {
        if (width <= 0 || height <= 0 || stride < width * 4) return new List<Rgb>();

        // Downsample to at most 48×48 samples by stepping.
        int stepX = Math.Max(1, width / 48);
        int stepY = Math.Max(1, height / 48);

        var filtered = CountBuckets(bgra, width, height, stride, stepX, stepY, applyBrightnessFilter: true);
        // Dark/moody artwork: fall back to the unfiltered set.
        var buckets = filtered.Count > 0
            ? filtered
            : CountBuckets(bgra, width, height, stride, stepX, stepY, applyBrightnessFilter: false);

        var sorted = buckets
            .OrderByDescending(kv => kv.Value.Count)
            .Select(kv => (Color: kv.Value.Average, kv.Value.Count));

        var results = new List<Rgb>();
        foreach (var (color, _) in sorted)
        {
            bool nearDuplicate = results.Any(existing => DistanceSquared(existing, color) < 0.02);
            if (nearDuplicate) continue;
            results.Add(color);
            if (results.Count >= count) break;
        }
        return results;
    }

    private sealed class Bucket
    {
        public long SumR, SumG, SumB;
        public int Count;
        public Rgb Average => new(
            (byte)Math.Clamp(SumR / Math.Max(1, Count), 0, 255),
            (byte)Math.Clamp(SumG / Math.Max(1, Count), 0, 255),
            (byte)Math.Clamp(SumB / Math.Max(1, Count), 0, 255));
    }

    private static Dictionary<int, Bucket> CountBuckets(
        ReadOnlySpan<byte> bgra, int width, int height, int stride,
        int stepX, int stepY, bool applyBrightnessFilter)
    {
        var buckets = new Dictionary<int, Bucket>();
        for (int y = 0; y < height; y += stepY)
        {
            int row = y * stride;
            if (row + width * 4 > bgra.Length) break;
            for (int x = 0; x < width; x += stepX)
            {
                int i = row + x * 4;
                byte b = bgra[i], g = bgra[i + 1], r = bgra[i + 2], a = bgra[i + 3];
                if (a <= 32) continue;
                if (applyBrightnessFilter)
                {
                    double brightness = (r + g + b) / 3.0;
                    if (brightness <= 24 || brightness >= 250) continue;
                }
                int key = ((r / 32) << 10) | ((g / 32) << 5) | (b / 32);
                if (!buckets.TryGetValue(key, out var bucket))
                {
                    bucket = new Bucket();
                    buckets[key] = bucket;
                }
                bucket.SumR += r;
                bucket.SumG += g;
                bucket.SumB += b;
                bucket.Count++;
            }
        }
        return buckets;
    }

    private static double DistanceSquared(Rgb a, Rgb b)
    {
        double dr = (a.R - b.R) / 255.0;
        double dg = (a.G - b.G) / 255.0;
        double db = (a.B - b.B) / 255.0;
        return dr * dr + dg * dg + db * db;
    }
}
