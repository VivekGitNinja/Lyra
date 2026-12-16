using Lyra.Windows.Audio;
using Xunit;

namespace Lyra.Windows.Tests;

public class FftAnalyzerTests
{
    private const int SampleRate = 48000;

    private static float[] Sine(double frequency, int count, double amplitude = 0.9)
    {
        var samples = new float[count];
        for (int i = 0; i < count; i++)
            samples[i] = (float)(amplitude * Math.Sin(2 * Math.PI * frequency * i / SampleRate));
        return samples;
    }

    [Fact]
    public void SilenceProducesNearZeroBands()
    {
        var fft = new FftAnalyzer();
        var bands = fft.Magnitudes(new float[2048]);
        Assert.Equal(48, bands.Length);
        Assert.All(bands, b => Assert.InRange(b, 0f, 0.05f));
    }

    [Fact]
    public void TooFewSamplesProducesZeros()
    {
        var fft = new FftAnalyzer();
        var bands = fft.Magnitudes(new float[100]);
        Assert.All(bands, b => Assert.Equal(0f, b));
    }

    [Fact]
    public void SineWavePeaksInExpectedBand()
    {
        var fft = new FftAnalyzer();
        var bands = fft.Magnitudes(Sine(440, 2048));
        int peak = Array.IndexOf(bands, bands.Max());
        // 440 Hz at 48 kHz, FFT 2048: bin ~18.8 of 1024 usable.
        // Band b covers fraction (b/48)^1.6 .. ((b+1)/48)^1.6 of 1024 bins.
        double fraction = 18.8 / 1024;
        int expected = (int)Math.Floor(Math.Pow(fraction, 1 / 1.6) * 48);
        Assert.InRange(peak, expected - 1, expected + 1);
        // Band averaging + Hann scalloping put a 0.9-amplitude sine near 0.5;
        // silence stays below 0.05, so 0.4 is a meaningful "strong" bar.
        Assert.True(bands[peak] > 0.4f, $"peak band value {bands[peak]} should be strong");
        Assert.All(bands, b => Assert.InRange(b, 0f, 1f));
    }

    [Fact]
    public void LouderSineGivesHigherPeak()
    {
        var fft = new FftAnalyzer();
        float quiet = fft.Magnitudes(Sine(1000, 2048, 0.05)).Max();
        float loud = fft.Magnitudes(Sine(1000, 2048, 0.9)).Max();
        Assert.True(loud > quiet + 0.1f, $"loud {loud} vs quiet {quiet}");
    }
}

public class BeatDetectorTests
{
    [Fact]
    public void OnsetProducesPulseThenDecays()
    {
        var detector = new BeatDetector();
        var quiet = new float[48];
        var loud = new float[48];
        Array.Fill(loud, 0.9f);

        for (int i = 0; i < 20; i++) detector.Process(quiet);
        float pulse = detector.Process(loud);
        Assert.True(pulse > 0.5f, $"expected a beat pulse, got {pulse}");

        // Holding the same loud level: flux drops to zero, pulse decays.
        float last = pulse;
        for (int i = 0; i < 30; i++) last = detector.Process(loud);
        Assert.True(last < 0.05f, $"pulse should decay, got {last}");
    }

    [Fact]
    public void EmptyInputIsSafe()
    {
        var detector = new BeatDetector();
        Assert.Equal(0f, detector.Process(ReadOnlySpan<float>.Empty));
    }
}
