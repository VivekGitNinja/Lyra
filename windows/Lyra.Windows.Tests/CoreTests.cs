using Lyra.Windows.Core;
using Xunit;

namespace Lyra.Windows.Tests;

public class PerimeterMathTests
{
    private static readonly RectD Rect = new(10, 10, 200, 100);
    private const double R = 28;

    [Fact]
    public void LengthMatchesFormula()
    {
        double expected = 2 * (200 - 56) + 2 * (100 - 56) + 2 * Math.PI * 28;
        Assert.Equal(expected, PerimeterMath.PerimeterLength(Rect, R), 6);
    }

    [Fact]
    public void DistanceZeroIsTopEdgeStart()
    {
        var p = PerimeterMath.PerimeterPoint(Rect, R, 0);
        Assert.Equal(10 + 28, p.X, 6);
        Assert.Equal(10, p.Y, 6);
    }

    [Fact]
    public void PointsStayOnPerimeter()
    {
        double perimeter = PerimeterMath.PerimeterLength(Rect, R);
        for (int i = 0; i < 200; i++)
        {
            var p = PerimeterMath.PerimeterPoint(Rect, R, perimeter * i / 200);
            Assert.InRange(p.X, Rect.MinX - 0.001, Rect.MaxX + 0.001);
            Assert.InRange(p.Y, Rect.MinY - 0.001, Rect.MaxY + 0.001);
            bool onStraight = Math.Abs(p.Y - Rect.MinY) < 0.001 || Math.Abs(p.Y - Rect.MaxY) < 0.001
                || Math.Abs(p.X - Rect.MinX) < 0.001 || Math.Abs(p.X - Rect.MaxX) < 0.001;
            bool onArc =
                NearArc(p, Rect.MaxX - R, Rect.MinY + R) || NearArc(p, Rect.MaxX - R, Rect.MaxY - R)
                || NearArc(p, Rect.MinX + R, Rect.MaxY - R) || NearArc(p, Rect.MinX + R, Rect.MinY + R);
            Assert.True(onStraight || onArc, $"point {p} not on perimeter");
        }
    }

    private static bool NearArc(Vec p, double cx, double cy)
        => Math.Abs(Math.Sqrt((p.X - cx) * (p.X - cx) + (p.Y - cy) * (p.Y - cy)) - R) < 0.01;

    [Fact]
    public void WrapsAroundAndHandlesNegative()
    {
        double perimeter = PerimeterMath.PerimeterLength(Rect, R);
        var a = PerimeterMath.PerimeterPoint(Rect, R, 50);
        var b = PerimeterMath.PerimeterPoint(Rect, R, 50 + perimeter);
        var c = PerimeterMath.PerimeterPoint(Rect, R, 50 - perimeter);
        Assert.Equal(a.X, b.X, 6);
        Assert.Equal(a.Y, b.Y, 6);
        Assert.Equal(a.X, c.X, 6);
        Assert.Equal(a.Y, c.Y, 6);
    }

    [Fact]
    public void DegenerateRectIsSafe()
    {
        var p = PerimeterMath.PerimeterPoint(new RectD(0, 0, 0, 0), 28, 10);
        Assert.Equal(0, p.X);
        Assert.Equal(0, p.Y);
    }
}

public class PeakStoreTests
{
    [Fact]
    public void PeaksHoldThenDecay()
    {
        var store = new PeakStore();
        var first = store.Update(new double[] { 0.9, 0.2 }, now: 0);
        Assert.Equal(0.9, first[0], 6);
        var later = store.Update(new double[] { 0.1, 0.1 }, now: 1.0);
        Assert.Equal(0.35, later[0], 6);
        Assert.Equal(0.1, later[1], 6);
    }
}

public class SettingsTests
{
    [Fact]
    public void JsonRoundTripPreservesValues()
    {
        var settings = new LyraSettings
        {
            ShowClock = false,
            ClockStyle = ClockStyle.Analog,
            ShowSeconds = true,
            VisualizerStyle = VisualizerStyle.Starfield,
            VisualizerColorMode = VisualizerColorMode.Rainbow,
            LyricStyle = LyricStyle.Ticker,
            GlowEffect = GlowEffect.Meteor,
            GlowIntensity = 0.42,
            GradientColorCount = 1,
            AnimationMode = AnimationMode.Idle,
            AnimationSpeed = AnimationSpeed.Fast,
            SleepTimerMinutes = 30,
            SleepPauseMusic = false,
            MonitorIndex = 1,
            StartWithWindows = true,
        };
        var restored = LyraSettings.FromJson(settings.ToJson());
        Assert.False(restored.ShowClock);
        Assert.Equal(ClockStyle.Analog, restored.ClockStyle);
        Assert.True(restored.ShowSeconds);
        Assert.Equal(VisualizerStyle.Starfield, restored.VisualizerStyle);
        Assert.Equal(VisualizerColorMode.Rainbow, restored.VisualizerColorMode);
        Assert.Equal(LyricStyle.Ticker, restored.LyricStyle);
        Assert.Equal(GlowEffect.Meteor, restored.GlowEffect);
        Assert.Equal(0.42, restored.GlowIntensity, 6);
        Assert.Equal(1, restored.GradientColorCount);
        Assert.Equal(AnimationMode.Idle, restored.AnimationMode);
        Assert.Equal(AnimationSpeed.Fast, restored.AnimationSpeed);
        Assert.Equal(30, restored.SleepTimerMinutes);
        Assert.False(restored.SleepPauseMusic);
        Assert.Equal(1, restored.MonitorIndex);
        Assert.True(restored.StartWithWindows);
    }

    [Fact]
    public void CorruptJsonFallsBackToDefaults()
    {
        var restored = LyraSettings.FromJson("{not json");
        Assert.True(restored.ShowClock);
        Assert.Equal(VisualizerStyle.Radial, restored.VisualizerStyle);
    }

    [Fact]
    public void DefaultsMirrorMacOs()
    {
        var s = new LyraSettings();
        Assert.True(s.ShowClock);
        Assert.Equal(ClockStyle.Digital, s.ClockStyle);
        Assert.Equal(AnimationMode.MusicSync, s.AnimationMode);
        Assert.Equal(VisualizerStyle.Radial, s.VisualizerStyle);
        Assert.Equal(VisualizerColorMode.Album, s.VisualizerColorMode);
        Assert.Equal(LyricStyle.Constellation, s.LyricStyle);
        Assert.Equal(GlowEffect.Ambience, s.GlowEffect);
        Assert.Equal(0.8, s.GlowIntensity, 6);
        Assert.Equal(2, s.GradientColorCount);
    }

    [Fact]
    public void ScenesApplyExpectedCombos()
    {
        var s = new LyraSettings();
        s.ApplyScene(LyraScene.Party);
        Assert.Equal(VisualizerStyle.SpectrumRing, s.VisualizerStyle);
        Assert.Equal(VisualizerColorMode.Rainbow, s.VisualizerColorMode);
        Assert.Equal(GlowEffect.Meteor, s.GlowEffect);
        Assert.Equal(LyricStyle.Bounce, s.LyricStyle);
        Assert.Equal(AnimationSpeed.Fast, s.AnimationSpeed);
        Assert.Equal(1.0, s.GlowIntensity, 6);

        s.ApplyScene(LyraScene.Focus);
        Assert.Equal(VisualizerStyle.Wave, s.VisualizerStyle);
        Assert.False(s.ShowLyrics);

        s.ApplyScene(LyraScene.Sleep);
        Assert.Equal(VisualizerStyle.Starfield, s.VisualizerStyle);
        Assert.Equal(GlowEffect.Starlight, s.GlowEffect);
        Assert.Equal(AnimationMode.Idle, s.AnimationMode);
    }

    [Fact]
    public void CyclingWrapsAround()
    {
        var s = new LyraSettings { VisualizerStyle = VisualizerStyle.VuArcs };
        s.CycleVisualizer();
        Assert.Equal(VisualizerStyle.Radial, s.VisualizerStyle);
        s.GlowEffect = GlowEffect.Fireflies;
        s.CycleGlowEffect();
        Assert.Equal(GlowEffect.EdgeGlow, s.GlowEffect);
    }
}
