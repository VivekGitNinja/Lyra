using System.ComponentModel;
using System.Runtime.CompilerServices;
using NAudio.Wave;

namespace Lyra.Windows.Audio;

/// <summary>
/// Captures system audio (what you hear) through WASAPI loopback and turns
/// it into spectrum bands + a beat pulse, mirroring the macOS CoreAudio tap.
/// No microphone is used; nothing is recorded or stored. If loopback is
/// unavailable the monitor stays inactive and visualizers fall back to
/// their idle animation.
/// </summary>
public sealed class AudioLevelMonitor : INotifyPropertyChanged, IDisposable
{
    private const int FftSize = 2048;
    private const int BandCount = 48;

    private readonly FftAnalyzer _fft = new(FftSize, BandCount);
    private readonly BeatDetector _beatDetector = new();
    private readonly object _lock = new();
    private readonly List<float> _ring = new();

    private WasapiLoopbackCapture? _capture;
    private Timer? _timer;
    private bool _disposed;

    public event PropertyChangedEventHandler? PropertyChanged;

    /// <summary>48 normalised spectrum bands, low frequencies first. Updated ~30×/s.</summary>
    public float[] Bands { get; private set; } = new float[BandCount];

    /// <summary>Overall loudness 0..1.</summary>
    public float Rms { get; private set; }

    /// <summary>Beat pulse 0..1, spikes on each beat and decays.</summary>
    public float BeatPulse { get; private set; }

    /// <summary>True while loopback capture is running.</summary>
    public bool IsActive { get; private set; }

    public void Start()
    {
        if (_capture != null || _disposed) return;
        if (!OperatingSystem.IsWindows())
        {
            IsActive = false;
            return;
        }
        try
        {
            _capture = new WasapiLoopbackCapture();
            _capture.DataAvailable += OnDataAvailable;
            _capture.RecordingStopped += OnRecordingStopped;
            _capture.StartRecording();
            IsActive = true;
        }
        catch
        {
            // No loopback device / format unsupported: idle fallback.
            _capture?.Dispose();
            _capture = null;
            IsActive = false;
            return;
        }
        OnPropertyChanged(nameof(IsActive));

        // Analyse the newest samples ~30 times a second.
        _timer = new Timer(_ => Analyse(), null, 0, 33);
    }

    public void Stop()
    {
        _timer?.Dispose();
        _timer = null;
        if (_capture != null)
        {
            try { _capture.StopRecording(); } catch { /* already stopped */ }
            _capture.DataAvailable -= OnDataAvailable;
            _capture.RecordingStopped -= OnRecordingStopped;
            _capture.Dispose();
            _capture = null;
        }
        IsActive = false;
        OnPropertyChanged(nameof(IsActive));
    }

    private void OnRecordingStopped(object? sender, StoppedEventArgs e)
    {
        // Device removed/changed: mark inactive; Start() can be retried.
        IsActive = false;
        OnPropertyChanged(nameof(IsActive));
    }

    private void OnDataAvailable(object? sender, WaveInEventArgs e)
    {
        if (_capture == null) return;
        var format = _capture.WaveFormat;
        int channels = Math.Max(1, format.Channels);
        lock (_lock)
        {
            if (format.BitsPerSample == 32 && format.Encoding == WaveFormatEncoding.IeeeFloat)
            {
                int frames = e.BytesRecorded / (4 * channels);
                for (int f = 0; f < frames; f++)
                {
                    float sum = 0;
                    for (int c = 0; c < channels; c++)
                    {
                        int offset = (f * channels + c) * 4;
                        sum += BitConverter.ToSingle(e.Buffer, offset);
                    }
                    _ring.Add(sum / channels);
                }
            }
            else if (format.BitsPerSample == 16)
            {
                int frames = e.BytesRecorded / (2 * channels);
                for (int f = 0; f < frames; f++)
                {
                    float sum = 0;
                    for (int c = 0; c < channels; c++)
                    {
                        int offset = (f * channels + c) * 2;
                        sum += BitConverter.ToInt16(e.Buffer, offset) / 32768f;
                    }
                    _ring.Add(sum / channels);
                }
            }
            else if (format.BitsPerSample == 24)
            {
                int frames = e.BytesRecorded / (3 * channels);
                for (int f = 0; f < frames; f++)
                {
                    float sum = 0;
                    for (int c = 0; c < channels; c++)
                    {
                        int offset = (f * channels + c) * 3;
                        int v = e.Buffer[offset] | (e.Buffer[offset + 1] << 8) | (e.Buffer[offset + 2] << 16);
                        if ((v & 0x800000) != 0) v |= unchecked((int)0xFF000000);
                        sum += v / 8388608f;
                    }
                    _ring.Add(sum / channels);
                }
            }
            // Trim in batches (RemoveRange is O(n)); analysis needs the
            // newest FftSize samples.
            if (_ring.Count > 32768)
                _ring.RemoveRange(0, _ring.Count - 16384);
        }
    }

    private void Analyse()
    {
        float[] samples;
        lock (_lock)
        {
            if (_ring.Count < FftSize) return;
            samples = _ring.Skip(_ring.Count - FftSize).ToArray();
        }

        // RMS loudness.
        double sumSq = 0;
        foreach (float s in samples) sumSq += s * s;
        double meanSquare = sumSq / samples.Length;
        Rms = Math.Min(1f, (float)(Math.Sqrt(meanSquare) * 2.5));

        // Spectrum + beat, with the same smoothing as macOS
        // (peak-hold decay 0.82 per frame).
        float[] newBands = _fft.Magnitudes(samples);
        var smoothed = (float[])Bands.Clone();
        for (int i = 0; i < Math.Min(newBands.Length, smoothed.Length); i++)
            smoothed[i] = Math.Max(newBands[i], smoothed[i] * 0.82f);
        Bands = smoothed;
        BeatPulse = _beatDetector.Process(newBands);

        OnPropertyChanged(nameof(Bands));
        OnPropertyChanged(nameof(Rms));
        OnPropertyChanged(nameof(BeatPulse));
    }

    public void Dispose()
    {
        _disposed = true;
        Stop();
    }

    private void OnPropertyChanged([CallerMemberName] string? name = null)
        => PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));
}
