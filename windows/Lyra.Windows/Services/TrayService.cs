using Avalonia;
using Avalonia.Controls;
using Avalonia.Media.Imaging;
using Avalonia.Platform;
using Lyra.Windows.Core;

namespace Lyra.Windows.Services;

/// <summary>
/// System-tray icon + menu (the Windows counterpart of the macOS
/// menu-bar extra). Menu is rebuilt whenever playback/scene state changes.
/// </summary>
public sealed class TrayService : IDisposable
{
    private readonly TrayIcon _trayIcon = new();
    private bool _disposed;

    public event Action? ToggleNightMode;
    public event Action? PlayPause;
    public event Action? Next;
    public event Action? Previous;
    public event Action<LyraScene>? SceneChosen;
    public event Action<int>? SleepTimerChosen;
    public event Action? OpenSettings;
    public event Action? CheckForUpdates;
    public event Action? Quit;

    public void Start()
    {
        try
        {
            using var stream = AssetLoader.Open(new Uri("avares://Lyra/Assets/lyra.png"));
            _trayIcon.Icon = new WindowIcon(stream);
        }
        catch
        {
            // Icon asset missing: tray still works without it.
        }
        _trayIcon.ToolTipText = "Lyra — night music";
        _trayIcon.Clicked += (_, _) => ToggleNightMode?.Invoke();
        TrayIcon.SetIcons(Application.Current!, new TrayIcons { _trayIcon });
    }

    public void RebuildMenu(bool nightModeVisible, bool isPlaying, string trackLabel,
        int sleepMinutes, string? sleepRemaining)
    {
        var menu = new NativeMenu();

        var track = new NativeMenuItem(trackLabel) { IsEnabled = false };
        menu.Add(track);
        menu.Add(new NativeMenuItemSeparator());

        var toggle = new NativeMenuItem(nightModeVisible ? "Hide Night Mode" : "Show Night Mode");
        toggle.Click += (_, _) => ToggleNightMode?.Invoke();
        menu.Add(toggle);

        var playPause = new NativeMenuItem(isPlaying ? "Pause" : "Play");
        playPause.Click += (_, _) => PlayPause?.Invoke();
        menu.Add(playPause);

        var next = new NativeMenuItem("Next Track");
        next.Click += (_, _) => Next?.Invoke();
        menu.Add(next);

        var previous = new NativeMenuItem("Previous Track");
        previous.Click += (_, _) => Previous?.Invoke();
        menu.Add(previous);

        menu.Add(new NativeMenuItemSeparator());

        var scenes = new NativeMenuItem("Scenes") { Menu = new NativeMenu() };
        foreach (var scene in Enum.GetValues<LyraScene>())
        {
            var item = new NativeMenuItem(EnumNames.Display(scene));
            var captured = scene;
            item.Click += (_, _) => SceneChosen?.Invoke(captured);
            scenes.Menu.Add(item);
        }
        menu.Add(scenes);

        var sleep = new NativeMenuItem(sleepRemaining != null ? $"Sleep Timer ({sleepRemaining})" : "Sleep Timer") { Menu = new NativeMenu() };
        foreach (int minutes in new[] { 0, 15, 30, 45, 60 })
        {
            string label = minutes == 0 ? "Off" : $"{minutes} min";
            if (minutes == sleepMinutes) label = "● " + label;
            var item = new NativeMenuItem(label);
            int captured = minutes;
            item.Click += (_, _) => SleepTimerChosen?.Invoke(captured);
            sleep.Menu.Add(item);
        }
        menu.Add(sleep);

        menu.Add(new NativeMenuItemSeparator());

        var settings = new NativeMenuItem("Settings…");
        settings.Click += (_, _) => OpenSettings?.Invoke();
        menu.Add(settings);

        var updates = new NativeMenuItem("Check for Updates…");
        updates.Click += (_, _) => CheckForUpdates?.Invoke();
        menu.Add(updates);

        menu.Add(new NativeMenuItemSeparator());

        var quit = new NativeMenuItem("Quit Lyra");
        quit.Click += (_, _) => Quit?.Invoke();
        menu.Add(quit);

        _trayIcon.Menu = menu;
    }

    public void Dispose()
    {
        if (_disposed) return;
        _disposed = true;
        _trayIcon.Dispose();
    }
}
