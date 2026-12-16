using Avalonia;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;
using Lyra.Windows.Core;
using Lyra.Windows.Services;

namespace Lyra.Windows.Views;

/// <summary>
/// Settings window: every preference from the macOS app, plus the
/// Windows extras (monitor picker, start-with-Windows).
/// </summary>
public sealed class SettingsWindow : Window
{
    private readonly SettingsStore _store = SettingsStore.Shared;
    private readonly Action<int> _sleepTimerChanged;
    private readonly Func<IReadOnlyList<string>> _monitorNames;
    private readonly Action _checkUpdates;
    private readonly Action _quit;

    public SettingsWindow(Action<int> sleepTimerChanged, Func<IReadOnlyList<string>> monitorNames,
        Action checkUpdates, Action quit)
    {
        _sleepTimerChanged = sleepTimerChanged;
        _monitorNames = monitorNames;
        _checkUpdates = checkUpdates;
        _quit = quit;

        Title = "Lyra Settings";
        Width = 500;
        Height = 720;
        CanResize = false;
        Background = new SolidColorBrush(Avalonia.Media.Color.FromArgb(255, 11, 11, 16));

        var stack = new StackPanel { Spacing = 6, Margin = new Thickness(20) };
        stack.Children.Add(new TextBlock
        {
            Text = "Lyra",
            FontSize = 28,
            FontWeight = FontWeight.Light,
            Foreground = Brushes.White,
        });
        stack.Children.Add(new TextBlock
        {
            Text = "Night-setup music experience",
            FontSize = 13,
            Foreground = DrawWhite(0.5),
            Margin = new Thickness(0, 0, 0, 10),
        });

        // Scenes
        stack.Children.Add(Header("Scenes"));
        var sceneRow = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8 };
        foreach (var scene in Enum.GetValues<LyraScene>())
        {
            var captured = scene;
            var btn = new Button { Content = EnumNames.Display(scene), Padding = new Thickness(14, 6) };
            btn.Click += (_, _) => _store.Update(s => s.ApplyScene(captured));
            sceneRow.Children.Add(btn);
        }
        stack.Children.Add(sceneRow);

        // Night mode
        stack.Children.Add(Header("Night Mode"));
        stack.Children.Add(Check("Show clock", () => _store.Settings.ShowClock,
            v => _store.Update(s => s.ShowClock = v)));
        stack.Children.Add(Combo("Clock style", Enum.GetValues<ClockStyle>(), v => EnumNames.Display(v),
            () => _store.Settings.ClockStyle, v => _store.Update(s => s.ClockStyle = v)));
        stack.Children.Add(Check("Show seconds", () => _store.Settings.ShowSeconds,
            v => _store.Update(s => s.ShowSeconds = v)));
        stack.Children.Add(Check("Show visualizer", () => _store.Settings.ShowVisualizer,
            v => _store.Update(s => s.ShowVisualizer = v)));
        stack.Children.Add(Combo("Visualizer", Enum.GetValues<VisualizerStyle>(), v => EnumNames.Display(v),
            () => _store.Settings.VisualizerStyle, v => _store.Update(s => s.VisualizerStyle = v)));
        stack.Children.Add(Combo("Visualizer colours", Enum.GetValues<VisualizerColorMode>(), v => EnumNames.Display(v),
            () => _store.Settings.VisualizerColorMode, v => _store.Update(s => s.VisualizerColorMode = v)));
        stack.Children.Add(Check("Show lyrics", () => _store.Settings.ShowLyrics,
            v => _store.Update(s => s.ShowLyrics = v)));
        stack.Children.Add(Combo("Lyric style", Enum.GetValues<LyricStyle>(), v => EnumNames.Display(v),
            () => _store.Settings.LyricStyle, v => _store.Update(s => s.LyricStyle = v)));
        stack.Children.Add(Check("Show album art", () => _store.Settings.ShowAlbumArt,
            v => _store.Update(s => s.ShowAlbumArt = v)));

        // Glow
        stack.Children.Add(Header("Glow"));
        stack.Children.Add(Check("Edge glow", () => _store.Settings.EdgeGlowEnabled,
            v => _store.Update(s => s.EdgeGlowEnabled = v)));
        stack.Children.Add(Combo("Glow effect", Enum.GetValues<GlowEffect>(), v => EnumNames.Display(v),
            () => _store.Settings.GlowEffect, v => _store.Update(s => s.GlowEffect = v)));
        stack.Children.Add(SliderRow("Intensity", 0, 1, () => _store.Settings.GlowIntensity,
            v => _store.Update(s => s.GlowIntensity = v)));
        stack.Children.Add(Combo("Gradient colours", new[] { 1, 2 }, v => v.ToString(),
            () => _store.Settings.GradientColorCount, v => _store.Update(s => s.GradientColorCount = v)));

        // Animation
        stack.Children.Add(Header("Animation"));
        stack.Children.Add(Combo("Animation mode", Enum.GetValues<AnimationMode>(), v => EnumNames.Display(v),
            () => _store.Settings.AnimationMode, v => _store.Update(s => s.AnimationMode = v)));
        stack.Children.Add(Combo("Speed", Enum.GetValues<AnimationSpeed>(), v => EnumNames.Display(v),
            () => _store.Settings.AnimationSpeed, v => _store.Update(s => s.AnimationSpeed = v)));

        // Sleep timer
        stack.Children.Add(Header("Sleep Timer"));
        stack.Children.Add(Combo("Turn off night mode after", new[] { 0, 15, 30, 45, 60 },
            v => v == 0 ? "Off" : $"{v} min",
            () => _store.Settings.SleepTimerMinutes,
            v =>
            {
                _store.Update(s => s.SleepTimerMinutes = v);
                _sleepTimerChanged(v);
            }));
        stack.Children.Add(Check("Pause music when timer ends", () => _store.Settings.SleepPauseMusic,
            v => _store.Update(s => s.SleepPauseMusic = v)));

        // Display
        stack.Children.Add(Header("Display"));
        stack.Children.Add(MonitorRow());

        // System
        stack.Children.Add(Header("System"));
        stack.Children.Add(Check("Start with Windows", () => _store.Settings.StartWithWindows,
            v =>
            {
                _store.Update(s => s.StartWithWindows = v);
                StartupService.SetEnabled(v);
            }));
        stack.Children.Add(new TextBlock
        {
            Text = "Shortcuts: Ctrl+Win+N night mode · Ctrl+Win+Space play/pause · Ctrl+Win+←/→ prev/next · Ctrl+Win+V visualizer · Ctrl+Win+G glow",
            FontSize = 12,
            Foreground = DrawWhite(0.45),
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 4),
        });

        // About
        stack.Children.Add(Header("About"));
        stack.Children.Add(new TextBlock
        {
            Text = $"Lyra {SettingsStore.Version} — free and open source. Lyrics by LRCLIB.",
            FontSize = 12,
            Foreground = DrawWhite(0.5),
        });
        var aboutRow = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8, Margin = new Thickness(0, 6) };
        var updateBtn = new Button { Content = "Check for Updates", Padding = new Thickness(12, 6) };
        updateBtn.Click += (_, _) => _checkUpdates();
        var quitBtn = new Button { Content = "Quit Lyra", Padding = new Thickness(12, 6) };
        quitBtn.Click += (_, _) => _quit();
        aboutRow.Children.Add(updateBtn);
        aboutRow.Children.Add(quitBtn);
        stack.Children.Add(aboutRow);

        Content = new ScrollViewer { Content = stack };
    }

    private static SolidColorBrush DrawWhite(double alpha)
        => new(Avalonia.Media.Color.FromArgb((byte)Math.Round(Math.Clamp(alpha, 0, 1) * 255), 255, 255, 255));

    private static TextBlock Header(string text) => new()
    {
        Text = text,
        FontSize = 15,
        FontWeight = FontWeight.SemiBold,
        Foreground = Brushes.White,
        Margin = new Thickness(0, 14, 0, 4),
    };

    private Grid Row(string label, Control control)
    {
        var grid = new Grid { ColumnDefinitions = new ColumnDefinitions("*,Auto") };
        var text = new TextBlock { Text = label, FontSize = 13, Foreground = DrawWhite(0.85), VerticalAlignment = VerticalAlignment.Center };
        Grid.SetColumn(text, 0);
        Grid.SetColumn(control, 1);
        grid.Children.Add(text);
        grid.Children.Add(control);
        return grid;
    }

    private Control Check(string label, Func<bool> get, Action<bool> set)
    {
        var check = new CheckBox { IsChecked = get() };
        check.IsCheckedChanged += (_, _) => set(check.IsChecked == true);
        return Row(label, check);
    }

    private Control Combo<T>(string label, T[] values, Func<T, string> display, Func<T> get, Action<T> set)
    {
        var combo = new ComboBox
        {
            ItemsSource = values.Select(display).ToList(),
            SelectedIndex = Math.Max(0, Array.IndexOf(values, get())),
            MinWidth = 170,
        };
        combo.SelectionChanged += (_, _) =>
        {
            if (combo.SelectedIndex >= 0) set(values[combo.SelectedIndex]);
        };
        return Row(label, combo);
    }

    private Control SliderRow(string label, double min, double max, Func<double> get, Action<double> set)
    {
        var slider = new Slider { Minimum = min, Maximum = max, Value = get(), Width = 180 };
        slider.PropertyChanged += (_, e) =>
        {
            if (e.Property == Slider.ValueProperty) set(slider.Value);
        };
        return Row(label, slider);
    }

    private Control MonitorRow()
    {
        var names = new List<string> { "Primary display" };
        names.AddRange(_monitorNames());
        int selected = _store.Settings.MonitorIndex + 1;
        var combo = new ComboBox
        {
            ItemsSource = names,
            SelectedIndex = Math.Clamp(selected, 0, names.Count - 1),
            MinWidth = 200,
        };
        combo.SelectionChanged += (_, _) =>
        {
            if (combo.SelectedIndex >= 0)
                _store.Update(s => s.MonitorIndex = combo.SelectedIndex - 1);
        };
        return Row("Night mode display", combo);
    }
}
