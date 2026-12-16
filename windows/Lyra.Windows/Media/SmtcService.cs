using System.ComponentModel;
using System.Runtime.CompilerServices;
using Lyra.Windows.Core;
using Windows.Media.Control;

namespace Lyra.Windows.Media;

/// <summary>
/// Now-playing provider backed by the Windows system media transport
/// controls (SMTC) — the same sessions the Windows volume flyout shows.
/// Polls once a second and also listens to session events. Position is
/// interpolated between polls for smooth lyrics/seek (mirrors macOS).
/// </summary>
public sealed class SmtcService : INotifyPropertyChanged, IDisposable
{
    private GlobalSystemMediaTransportControlsSessionManager? _manager;
    private GlobalSystemMediaTransportControlsSession? _session;
    private Timer? _timer;
    private bool _disposed;
    private DateTimeOffset _positionStamp = DateTimeOffset.UtcNow;

    public event PropertyChangedEventHandler? PropertyChanged;

    public Track CurrentTrack { get; private set; } = Track.Placeholder;
    public bool IsPlaying { get; private set; }
    public double Position { get; private set; }
    public double Duration { get; private set; }
    public List<Rgb> DominantColors { get; private set; } = new();
    public Rgb Accent => DominantColors.Count > 0 ? DominantColors[0] : new Rgb(120, 130, 255);
    public Rgb Accent2 => DominantColors.Count > 1 ? DominantColors[1] : Accent;
    public Rgb Accent3 => DominantColors.Count > 2 ? DominantColors[2] : Accent2;

    /// <summary>Position interpolated since the last poll, clamped to the track.</summary>
    public double SmoothPosition
    {
        get
        {
            if (!IsPlaying) return Position;
            double elapsed = (DateTimeOffset.UtcNow - _positionStamp).TotalSeconds;
            double p = Position + elapsed;
            return Duration > 0 ? Math.Min(p, Duration) : p;
        }
    }

    public async void Start()
    {
        try
        {
            _manager = await GlobalSystemMediaTransportControlsSessionManager.RequestAsync();
            _manager.CurrentSessionChanged += OnCurrentSessionChanged;
            AttachSession(_manager.GetCurrentSession());
        }
        catch
        {
            // SMTC unavailable (old Windows / service down): stay on placeholder.
            return;
        }
        _timer = new Timer(async _ => await RefreshAsync().ConfigureAwait(false), null, 0, 1000);
    }

    private void OnCurrentSessionChanged(
        GlobalSystemMediaTransportControlsSessionManager sender, CurrentSessionChangedEventArgs args)
    {
        AttachSession(sender.GetCurrentSession());
        _ = RefreshAsync();
    }

    private void AttachSession(GlobalSystemMediaTransportControlsSession? session)
    {
        if (_session != null)
        {
            _session.MediaPropertiesChanged -= OnSessionMediaChanged;
            _session.PlaybackInfoChanged -= OnSessionPlaybackChanged;
            _session.TimelinePropertiesChanged -= OnSessionTimelineChanged;
        }
        _session = session;
        if (_session != null)
        {
            _session.MediaPropertiesChanged += OnSessionMediaChanged;
            _session.PlaybackInfoChanged += OnSessionPlaybackChanged;
            _session.TimelinePropertiesChanged += OnSessionTimelineChanged;
        }
    }

    private void OnSessionMediaChanged(GlobalSystemMediaTransportControlsSession s, MediaPropertiesChangedEventArgs e)
        => _ = RefreshAsync();

    private void OnSessionPlaybackChanged(GlobalSystemMediaTransportControlsSession s, PlaybackInfoChangedEventArgs e)
        => _ = RefreshAsync();

    private void OnSessionTimelineChanged(GlobalSystemMediaTransportControlsSession s, TimelinePropertiesChangedEventArgs e)
        => _ = RefreshAsync();

    private async Task RefreshAsync()
    {
        if (_disposed) return;
        try
        {
            if (_session == null)
            {
                SetPlaceholder();
                return;
            }

            var properties = await _session.TryGetMediaPropertiesAsync();
            var playback = _session.GetPlaybackInfo();
            var timeline = _session.GetTimelineProperties();

            IsPlaying = playback.PlaybackStatus == GlobalSystemMediaTransportControlsSessionPlaybackStatus.Playing;
            double duration = (timeline.EndTime - timeline.StartTime).TotalSeconds;
            Duration = Math.Max(0, duration);
            Position = Math.Max(0, (timeline.Position - timeline.StartTime).TotalSeconds);
            _positionStamp = DateTimeOffset.UtcNow;

            string title = properties.Title ?? "";
            if (string.IsNullOrWhiteSpace(title))
            {
                SetPlaceholder();
                return;
            }
            string artist = properties.Artist ?? "";
            string album = properties.AlbumTitle ?? "";
            string identity = $"{title} — {artist} — {album}";

            byte[]? artwork = CurrentTrack.ArtworkData;
            if (identity != CurrentTrack.Identity)
            {
                artwork = null;
                DominantColors = new List<Rgb>();
                if (properties.Thumbnail != null)
                {
                    try
                    {
                        using var stream = await properties.Thumbnail.OpenReadAsync();
                        using var net = stream.AsStreamForRead();
                        using var ms = new MemoryStream();
                        await net.CopyToAsync(ms);
                        artwork = ms.ToArray();
                    }
                    catch
                    {
                        artwork = null;
                    }
                }
            }

            CurrentTrack = new Track(title, artist, album, Duration, artwork);
            NotifyAll();
        }
        catch
        {
            // Session went away mid-poll: keep last known state.
        }
    }

    private void SetPlaceholder()
    {
        if (CurrentTrack.Title == Track.Placeholder.Title && !IsPlaying) return;
        CurrentTrack = Track.Placeholder;
        IsPlaying = false;
        Position = 0;
        Duration = 0;
        DominantColors = new List<Rgb>();
        NotifyAll();
    }

    /// <summary>Called by the artwork pipeline once colours are extracted.</summary>
    public void SetDominantColors(List<Rgb> colors)
    {
        DominantColors = colors;
        OnPropertyChanged(nameof(DominantColors));
        OnPropertyChanged(nameof(Accent));
        OnPropertyChanged(nameof(Accent2));
        OnPropertyChanged(nameof(Accent3));
    }

    // MARK: - Transport controls

    public async Task PlayPauseAsync()
    {
        try
        {
            if (_session == null) return;
            if (IsPlaying) await _session.TryPauseAsync();
            else await _session.TryPlayAsync();
        }
        catch { /* session gone */ }
        _ = RefreshAsync();
    }

    public async Task NextAsync()
    {
        try { if (_session != null) await _session.TrySkipNextAsync(); }
        catch { /* session gone */ }
        _ = RefreshAsync();
    }

    public async Task PreviousAsync()
    {
        try { if (_session != null) await _session.TrySkipPreviousAsync(); }
        catch { /* session gone */ }
        _ = RefreshAsync();
    }

    public async Task SeekAsync(double seconds)
    {
        try
        {
            if (_session == null || !double.IsFinite(seconds)) return;
            var timeline = _session.GetTimelineProperties();
            double clamped = Duration > 0 ? Math.Clamp(seconds, 0, Duration) : Math.Max(0, seconds);
            long ticks = timeline.StartTime.Ticks + (long)(clamped * TimeSpan.TicksPerSecond);
            await _session.TryChangePlaybackPositionAsync(ticks);
            Position = clamped;
            _positionStamp = DateTimeOffset.UtcNow;
            OnPropertyChanged(nameof(Position));
        }
        catch { /* session gone */ }
    }

    private void NotifyAll()
    {
        OnPropertyChanged(nameof(CurrentTrack));
        OnPropertyChanged(nameof(IsPlaying));
        OnPropertyChanged(nameof(Position));
        OnPropertyChanged(nameof(Duration));
    }

    public void Dispose()
    {
        _disposed = true;
        _timer?.Dispose();
        if (_manager != null) _manager.CurrentSessionChanged -= OnCurrentSessionChanged;
        AttachSession(null);
    }

    private void OnPropertyChanged([CallerMemberName] string? name = null)
        => PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));
}
