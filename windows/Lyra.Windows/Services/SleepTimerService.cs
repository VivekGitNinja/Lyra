namespace Lyra.Windows.Services;

/// <summary>
/// Sleep timer: counts down from the chosen minutes; on fire the
/// coordinator fades out night mode and optionally pauses the music
/// (mirrors macOS).
/// </summary>
public sealed class SleepTimerService : IDisposable
{
    private Timer? _timer;
    private DateTimeOffset _deadline;

    public event Action? Fired;
    public event Action? RemainingChanged;

    public bool IsRunning => _timer != null;

    public TimeSpan Remaining
    {
        get
        {
            if (_timer == null) return TimeSpan.Zero;
            var r = _deadline - DateTimeOffset.UtcNow;
            return r < TimeSpan.Zero ? TimeSpan.Zero : r;
        }
    }

    public string RemainingText
    {
        get
        {
            var r = Remaining;
            return $"{(int)r.TotalMinutes}:{r.Seconds:D2}";
        }
    }

    public void Start(int minutes)
    {
        Stop();
        if (minutes <= 0) return;
        _deadline = DateTimeOffset.UtcNow.AddMinutes(minutes);
        _timer = new Timer(_ =>
        {
            if (DateTimeOffset.UtcNow >= _deadline)
            {
                Stop();
                Fired?.Invoke();
            }
            else
            {
                RemainingChanged?.Invoke();
            }
        }, null, 0, 1000);
        RemainingChanged?.Invoke();
    }

    public void Stop()
    {
        _timer?.Dispose();
        _timer = null;
        RemainingChanged?.Invoke();
    }

    public void Dispose() => Stop();
}
