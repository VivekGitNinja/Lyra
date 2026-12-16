namespace Lyra.Windows.Audio;

/// <summary>
/// Turns raw PCM samples into log-spaced spectrum bands (0..1).
/// Own radix-2 FFT with a Hann window, mirroring the macOS pipeline:
/// power → dB (10*log10, -80..0 window) → 0..1 → log-spaced bands
/// with exponent 1.6.
/// </summary>
public sealed class FftAnalyzer
{
    private readonly int _fftSize;
    private readonly int _bandCount;
    private readonly float[] _window;
    private readonly float[] _real;
    private readonly float[] _imag;

    public FftAnalyzer(int fftSize = 2048, int bandCount = 48)
    {
        if (fftSize <= 0 || (fftSize & (fftSize - 1)) != 0)
            throw new ArgumentException("FFT size must be a power of two.", nameof(fftSize));
        _fftSize = fftSize;
        _bandCount = bandCount;
        _window = new float[fftSize];
        for (int i = 0; i < fftSize; i++)
            _window[i] = 0.5f * (1f - MathF.Cos(2f * MathF.PI * i / fftSize));
        _real = new float[fftSize];
        _imag = new float[fftSize];
    }

    public int BandCount => _bandCount;
    public int FftSize => _fftSize;

    /// <summary>
    /// Returns <see cref="BandCount"/> normalised magnitudes for the given
    /// samples. Fewer than FFT-size samples → all zeros.
    /// </summary>
    public float[] Magnitudes(ReadOnlySpan<float> samples)
    {
        var bands = new float[_bandCount];
        if (samples.Length < _fftSize) return bands;

        for (int i = 0; i < _fftSize; i++)
        {
            _real[i] = samples[i] * _window[i];
            _imag[i] = 0f;
        }
        Fft(_real, _imag);

        int usable = _fftSize / 2;
        var mapped = new float[usable];
        // Normalise so a full-scale sine peaks near power 1.0: |X| for an
        // amplitude-1 sine through a Hann window is ~N/4, so divide power
        // by (N/4)^2. Then dB = 10*log10(power) spans -80..0, mapped to 0..1
        // (the range the macOS version documents).
        float norm = 1f / ((_fftSize / 4f) * (_fftSize / 4f));
        for (int i = 0; i < usable; i++)
        {
            float power = (_real[i] * _real[i] + _imag[i] * _imag[i]) * norm;
            float db = 10f * MathF.Log10(Math.Max(power, 1e-8f));
            mapped[i] = Math.Clamp((db + 80f) / 80f, 0f, 1f);
        }

        // Log-spaced bands: each band covers a growing slice of the spectrum.
        for (int b = 0; b < _bandCount; b++)
        {
            double t0 = Math.Pow((double)b / _bandCount, 1.6);
            double t1 = Math.Pow((double)(b + 1) / _bandCount, 1.6);
            int start = (int)(t0 * usable);
            int end = Math.Max(start + 1, (int)(t1 * usable));
            int hi = Math.Min(end, usable);
            float sum = 0;
            for (int i = start; i < hi; i++) sum += mapped[i];
            bands[b] = sum / Math.Max(1, hi - start);
        }
        return bands;
    }

    /// <summary>In-place iterative Cooley–Tukey radix-2 FFT (forward).</summary>
    internal static void Fft(float[] real, float[] imag)
    {
        int n = real.Length;
        // Bit-reversal permutation.
        for (int i = 1, j = 0; i < n; i++)
        {
            int bit = n >> 1;
            for (; (j & bit) != 0; bit >>= 1) j ^= bit;
            j ^= bit;
            if (i < j)
            {
                (real[i], real[j]) = (real[j], real[i]);
                (imag[i], imag[j]) = (imag[j], imag[i]);
            }
        }
        for (int len = 2; len <= n; len <<= 1)
        {
            double ang = -2 * Math.PI / len;
            float wlenR = (float)Math.Cos(ang);
            float wlenI = (float)Math.Sin(ang);
            for (int i = 0; i < n; i += len)
            {
                float wR = 1f, wI = 0f;
                for (int j = 0; j < len / 2; j++)
                {
                    int u = i + j;
                    int v = i + j + len / 2;
                    float vR = real[v] * wR - imag[v] * wI;
                    float vI = real[v] * wI + imag[v] * wR;
                    real[v] = real[u] - vR;
                    imag[v] = imag[u] - vI;
                    real[u] += vR;
                    imag[u] += vI;
                    float nextWR = wR * wlenR - wI * wlenI;
                    wI = wR * wlenI + wI * wlenR;
                    wR = nextWR;
                }
            }
        }
    }
}
