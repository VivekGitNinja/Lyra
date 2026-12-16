using Lyra.Windows.Color;
using Lyra.Windows.Core;
using Xunit;

namespace Lyra.Windows.Tests;

public class DominantColorExtractorTests
{
    private static byte[] MakeBgra(int w, int h, Func<int, int, (byte B, byte G, byte R, byte A)> pixel)
    {
        var buf = new byte[w * h * 4];
        for (int y = 0; y < h; y++)
        for (int x = 0; x < w; x++)
        {
            var (b, g, r, a) = pixel(x, y);
            int i = (y * w + x) * 4;
            buf[i] = b; buf[i + 1] = g; buf[i + 2] = r; buf[i + 3] = a;
        }
        return buf;
    }

    [Fact]
    public void SolidRedImageReturnsRed()
    {
        var buf = MakeBgra(48, 48, (_, _) => ((byte)30, (byte)30, (byte)220, (byte)255));
        var colors = DominantColorExtractor.Extract(buf, 48, 48, 48 * 4, count: 3);
        Assert.NotEmpty(colors);
        Assert.Equal(220, colors[0].R);
        Assert.Equal(30, colors[0].G);
        Assert.Equal(30, colors[0].B);
    }

    [Fact]
    public void MajorityColourWinsAndDuplicatesSkipped()
    {
        var buf = MakeBgra(48, 48, (x, _) => x < 34
            ? ((byte)180, (byte)160, (byte)20, (byte)255)
            : ((byte)20, (byte)140, (byte)240, (byte)255));
        var colors = DominantColorExtractor.Extract(buf, 48, 48, 48 * 4, count: 3);
        Assert.True(colors.Count >= 2);
        Assert.Equal(20, colors[0].R);
        Assert.Equal(240, colors[1].R);
    }

    [Fact]
    public void VeryDarkImageFallsBackToUnfiltered()
    {
        var buf = MakeBgra(48, 48, (_, _) => ((byte)10, (byte)10, (byte)10, (byte)255));
        var colors = DominantColorExtractor.Extract(buf, 48, 48, 48 * 4, count: 3);
        Assert.NotEmpty(colors);
        Assert.Equal(10, colors[0].R);
    }

    [Fact]
    public void TransparentPixelsIgnored()
    {
        var buf = MakeBgra(48, 48, (_, _) => ((byte)0, (byte)0, (byte)255, (byte)0));
        var colors = DominantColorExtractor.Extract(buf, 48, 48, 48 * 4, count: 3);
        Assert.Empty(colors);
    }

    [Fact]
    public void EmptyBufferIsSafe()
    {
        Assert.Empty(DominantColorExtractor.Extract(ReadOnlySpan<byte>.Empty, 0, 0, 0));
    }
}

public class ColorMathTests
{
    [Fact]
    public void BlendMidpoint()
    {
        var mid = new Rgb(0, 0, 0).Blend(new Rgb(255, 255, 255), 0.5);
        Assert.Equal(128, mid.R);
        Assert.Equal(128, mid.G);
        Assert.Equal(128, mid.B);
    }

    [Fact]
    public void Mix3EndpointsAndMidpoint()
    {
        var a = new Rgb(255, 0, 0);
        var b = new Rgb(0, 255, 0);
        var c = new Rgb(0, 0, 255);
        Assert.Equal(a, Rgb.Mix3(a, b, c, 0));
        Assert.Equal(b, Rgb.Mix3(a, b, c, 0.5));
        Assert.Equal(c, Rgb.Mix3(a, b, c, 1));
    }

    [Fact]
    public void HsvPrimaries()
    {
        Assert.Equal(new Rgb(255, 0, 0), Rgb.FromHsv(0, 1, 1));
        Assert.Equal(new Rgb(0, 255, 0), Rgb.FromHsv(1.0 / 3, 1, 1));
        Assert.Equal(new Rgb(0, 0, 255), Rgb.FromHsv(2.0 / 3, 1, 1));
    }

    [Fact]
    public void PaletteMonoScalesAlphaWithLevel()
    {
        var quiet = VisualizerPalette.Color(VisualizerColorMode.Mono, 0, 10, 0, 0, Rgb.White, Rgb.White, Rgb.White);
        var loud = VisualizerPalette.Color(VisualizerColorMode.Mono, 0, 10, 1, 0, Rgb.White, Rgb.White, Rgb.White);
        Assert.True(loud.A > quiet.A);
        Assert.Equal(255, loud.R);
    }
}
