using Avalonia;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Media.Imaging;
using Avalonia.Threading;
using Lyra.Windows.Audio;
using Lyra.Windows.Color;
using Lyra.Windows.Core;
using Lyra.Windows.Lyrics;
using Lyra.Windows.Media;
using Lyra.Windows.Services;
using Lyra.Windows.Views;
using SkiaSharp;

namespace Lyra.Windows;

/// <summary>
/// Wires everything together: media session, audio analysis, lyrics,
/// tray, hotkeys, sleep timer, windows. Mirrors the macOS AppDelegate.
/// </summary>
public sealed class AppCoordinator : IDisposable
{
    private readonly IClassicDesktopStyleApplicationLifetime _desktop;
    private readonly SmtcService _media = new();
    private readonly AudioLevelMonitor _audio = new();
    private readonly LyricsStore _lyrics = new();
    private readonly TrayService _tray = new();
    private readonly HotKeyService _hotKeys = new();
    private readonly SleepTimerService _sleepTimer = new();
    private readonly SettingsStore _store = SettingsStore.Shared;

    private NightModeWindow? _nightWindow;
    private SettingsWindow? _settingsWindow;
    private string _artworkIdentity = "";
    private bool _disposed;

    public AppCoordinator(IClassicDesktopStyleApplicationLifetime desktop)
    {
        _desktop = desktop;
    }

    public void Start()
    {
        _tray.ToggleNightMode += () => Dispatcher.UIThread.Post(ToggleNight);
        _tray.PlayPause += () => _ = _media.PlayPauseAsync();
        _tray.Next += () => _ = _media.NextAsync();
        _tray.Previous += () => _ = _media.PreviousAsync();
        _tray.SceneChosen += scene => _store.Update(s => s.ApplyScene(scene));
        _tray.SleepTimerChosen += minutes =>
        {
            _store.Update(s => s.SleepTimerMinutes = minutes);
            _sleepTimer.Start(minutes);
            RebuildTrayMenu();
        };
        _tray.OpenSettings += () => Dispatcher.UIThread.Post(OpenSettings);
        _tray.CheckForUpdates += () => _ = CheckForUpdatesAsync();
        _tray.Quit += () => Dispatcher.UIThread.Post(Quit);
        _tray.Start();

        _hotKeys.ToggleNightMode += () => Dispatcher.UIThread.Post(ToggleNight);
        _hotKeys.PlayPause += () => _ = _media.PlayPauseAsync();
        _hotKeys.Previous += () => _ = _media.PreviousAsync();
        _hotKeys.Next += () => _ = _media.NextAsync();
        _hotKeys.CycleVisualizer += () => _store.Update(s => s.CycleVisualizer());
        _hotKeys.CycleGlow += () => _store.Update(s => s.CycleGlowEffect());
        _hotKeys.Start();

        _sleepTimer.Fired += OnSleepTimerFired;
        _sleepTimer.RemainingChanged += () => Dispatcher.UIThread.Post(RebuildTrayMenu);

        _media.PropertyChanged += (_, e) =>
        {
            if (e.PropertyName == nameof(SmtcService.CurrentTrack) || e.PropertyName == nameof(SmtcService.IsPlaying))
                Dispatcher.UIThread.Post(OnTrackChanged);
        };

        _audio.Start();
        _media.Start();
        if (_store.Settings.SleepTimerMinutes > 0)
            _sleepTimer.Start(_store.Settings.SleepTimerMinutes);
        RebuildTrayMenu();
    }

    private NightModeWindow NightWindow => _nightWindow ??= new NightModeWindow(_media, _audio, _lyrics);

    private void ToggleNight()
    {
        NightWindow.ToggleNight();
        RebuildTrayMenu();
    }

    private void OnTrackChanged()
    {
        var track = _media.CurrentTrack;
        _lyrics.Load(track);
        if (track.Identity != _artworkIdentity)
        {
            _artworkIdentity = track.Identity;
            UpdateArtwork(track);
        }
        RebuildTrayMenu();
    }

    private void UpdateArtwork(Track track)
    {
        Bitmap? bitmap = null;
        List<Rgb> colors = new();
        if (track.ArtworkData is { Length: > 0 })
        {
            try
            {
                using var ms = new MemoryStream(track.ArtworkData);
                bitmap = new Bitmap(ms);
            }
            catch
            {
                bitmap = null;
            }
            try
            {
                using var sk = SKBitmap.Decode(track.ArtworkData);
                if (sk != null)
                {
                    using var small = sk.Resize(new SKImageInfo(48, 48), SKFilterQuality.Low);
                    if (small != null)
                    {
                        var pixels = small.Pixels;
                        var bgra = new byte[pixels.Length * 4];
                        for (int i = 0; i < pixels.Length; i++)
                        {
                            bgra[i * 4] = pixels[i].Blue;
                            bgra[i * 4 + 1] = pixels[i].Green;
                            bgra[i * 4 + 2] = pixels[i].Red;
                            bgra[i * 4 + 3] = pixels[i].Alpha;
                        }
                        colors = DominantColorExtractor.Extract(bgra, 48, 48, 48 * 4, count: 3);
                    }
                }
            }
            catch
            {
                colors = new List<Rgb>();
            }
        }
        _media.SetDominantColors(colors);
        NightWindow.SetArtwork(bitmap);
    }

    private void OpenSettings()
    {
        if (_settingsWindow == null)
        {
            _settingsWindow = new SettingsWindow(
                minutes => _sleepTimer.Start(minutes),
                () =>
                {
                    var screens = NightWindow.Screens.All;
                    var names = new List<string>();
                    for (int i = 0; i < screens.Count; i++)
                        names.Add($"Display {i + 1} — {screens[i].Bounds.Width}×{screens[i].Bounds.Height}");
                    return names;
                },
                () => _ = CheckForUpdatesAsync(),
                Quit);
            _settingsWindow.Closed += (_, _) => _settingsWindow = null;
        }
        _settingsWindow.Show();
        _settingsWindow.Activate();
    }

    private void OnSleepTimerFired()
    {
        Dispatcher.UIThread.Post(() =>
        {
            if (_nightWindow?.IsShown == true) _nightWindow.HideNight();
            if (_store.Settings.SleepPauseMusic && _media.IsPlaying)
                _ = _media.PlayPauseAsync();
            _store.Update(s => s.SleepTimerMinutes = 0);
            RebuildTrayMenu();
        });
    }

    private async Task CheckForUpdatesAsync()
    {
        var result = await UpdateChecker.CheckAsync().ConfigureAwait(false);
        Dispatcher.UIThread.Post(() =>
        {
            if (result.UpdateAvailable)
            {
                var win = new MessageWindow("Update available",
                    $"Lyra {result.LatestVersion} is out (you have {SettingsStore.Version}). Open the release page to download it?",
                    "Open Release Page", () => UpdateChecker.OpenReleasePage(result.ReleaseUrl));
                win.Show();
            }
            else if (result.Error != null)
            {
                new MessageWindow("Update check failed", result.Error).Show();
            }
            else
            {
                new MessageWindow("You're up to date", $"Lyra {SettingsStore.Version} is the latest version.").Show();
            }
        });
    }

    private void RebuildTrayMenu()
    {
        string label = _media.CurrentTrack.Title == Track.Placeholder.Title
            ? "No track playing"
            : $"{_media.CurrentTrack.Title} — {_media.CurrentTrack.Artist}";
        _tray.RebuildMenu(
            nightModeVisible: _nightWindow?.IsShown == true,
            isPlaying: _media.IsPlaying,
            trackLabel: label,
            sleepMinutes: _store.Settings.SleepTimerMinutes,
            sleepRemaining: _sleepTimer.IsRunning ? _sleepTimer.RemainingText : null);
    }

    private void Quit()
    {
        Dispose();
        _desktop.Shutdown();
    }

    public void Dispose()
    {
        if (_disposed) return;
        _disposed = true;
        _nightWindow?.DisposeWindow();
        _tray.Dispose();
        _hotKeys.Dispose();
        _sleepTimer.Dispose();
        _audio.Dispose();
        _media.Dispose();
    }
}
