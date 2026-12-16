namespace Lyra.Windows.Audio;

/// <summary>
/// Simple beat/onset detector based on spectral flux (mirrors macOS).
/// Keeps a running average of spectrum energy; when current energy jumps
/// well above the average it emits a pulse (1.0) that decays back to 0.
/// </summary>
public sealed class BeatDetector
{
    private float[] _previousBands = Array.Empty<float>();
    private float _averageFlux = 0.01f;

    public float Pulse { get; private set; }

    /// <summary>Feed one frame of spectrum bands; returns beat pulse 0..1.</summary>
    public float Process(ReadOnlySpan<float> bands)
    {
        if (bands.IsEmpty) return Pulse;

        // Spectral flux: sum of positive changes since the previous frame.
        float flux = 0;
        if (_previousBands.Length > 0)
        {
            int n = Math.Min(bands.Length, _previousBands.Length);
            for (int i = 0; i < n; i++)
            {
                float diff = bands[i] - _previousBands[i];
                if (diff > 0) flux += diff;
            }
        }
        _previousBands = bands.ToArray();

        // Adaptive threshold: flux must beat the running average.
        _averageFlux = _averageFlux * 0.92f + flux * 0.08f;
        float threshold = _averageFlux * 1.6f + 0.02f;
        if (flux > threshold) Pulse = 1.0f;

        // Decay the pulse.
        Pulse *= 0.86f;
        if (Pulse < 0.01f) Pulse = 0;
        return Pulse;
    }

    public void Reset()
    {
        _previousBands = Array.Empty<float>();
        _averageFlux = 0.01f;
        Pulse = 0;
    }
}
