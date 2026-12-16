using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Avalonia.Threading;
using Lyra.Windows.Audio;
using Lyra.Windows.Core;
using Lyra.Windows.Lyrics;
using Lyra.Windows.Media;
using Lyra.Windows.Rendering;

namespace Lyra.Windows.Views;

/// <summary>
/// Borderless full-screen night mode: clock, album art, visualizer,
/// lyrics and the glass now-playing card, wrapped by the glow overlay.
/// Esc hides; fades in/out via opacity.
/// </summary>
public sealed class NightModeWindow : Window
{
    private readonly SmtcService _media;
    private readonly AudioLevelMonitor _audio;
    private readonly LyricsStore _lyrics;
    private readonly SettingsStore _store = SettingsStore.Shared;

    private readonly GlowControl _glow;
    private readonly ClockControl _clock;
    private readonly VisualizerControl _visualizer;
    private readonly LyricsControl _lyricsControl;
    private readonly Border _artBorder;
    private readonly Image _artImage;
    private readonly TextBlock _artPlaceholder;
    private readonly Border _card;
    private readonly Image _thumb;
    private readonly TextBlock _titleText;
    private readonly TextBlock _artistText;
    private readonly SeekBarControl _seekBar;
    private readonly TextBlock _elapsedText;
    private readonly TextBlock _remainingText;
    private readonly Button _playButton;
    private readonly DispatcherTimer _frameTimer;

    private bool _seekDragging;
    private double _dragFraction;
    private int _tick;
    private Timer? _fadeTimer;

    public bool IsShown { get; private set; }

    public NightModeWindow(SmtcService media, AudioLevelMonitor audio, LyricsStore lyrics)
    {
        _media = media;
        _audio = audio;
        _lyrics = lyrics;

        Title = "Lyra Night Mode";
        SystemDecorations = SystemDecorations.None;
        CanResize = false;
        ShowInTaskbar = false;
        Topmost = true;
        Background = Brushes.Black;
        WindowState = WindowState.Normal;
        Opacity = 0;

        Func<IReadOnlyList<Rgb>> accents = () => _media.DominantColors;
        Func<LyraSettings> settings = () => _store.Settings;

        _glow = new GlowControl(audio, settings, accents);
        _clock = new ClockControl(settings, accents) { Width = 560, Height = 260 };
        _visualizer = new VisualizerControl(audio, settings, accents) { Width = 420, Height = 420 };
        _lyricsControl = new LyricsControl(lyrics, settings, accents, () => _media.SmoothPosition)
        { Width = 900, Height = 180 };

        _artImage = new Image { Stretch = Stretch.UniformToFill, Width = 220, Height = 220 };
        _artPlaceholder = new TextBlock
        {
            Text = "♪",
            FontSize = 64,
            Foreground = Draw.White(0.4),
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Center,
        };
        var artGrid = new Grid { Width = 220, Height = 220 };
        artGrid.Children.Add(new Border { Background = new SolidColorBrush(Avalonia.Media.Color.FromArgb(255, 24, 24, 34)), CornerRadius = new CornerRadius(18) });
        artGrid.Children.Add(_artPlaceholder);
        artGrid.Children.Add(_artImage);
        _artBorder = new Border
        {
            Child = artGrid,
            CornerRadius = new CornerRadius(18),
            ClipToBounds = true,
            BoxShadow = new BoxShadows(new BoxShadow
            {
                OffsetX = 0, OffsetY = 10, Blur = 28, Spread = 0,
                Color = Avalonia.Media.Color.FromArgb(90, 120, 130, 255),
            }),
        };

        // Glass now-playing card.
        _thumb = new Image { Width = 56, Height = 56, Stretch = Stretch.UniformToFill };
        var thumbBorder = new Border { Child = _thumb, CornerRadius = new CornerRadius(10), ClipToBounds = true, Width = 56, Height = 56 };
        _titleText = new TextBlock { FontSize = 16, FontWeight = FontWeight.SemiBold, Foreground = Brushes.White, TextTrimming = TextTrimming.CharacterEllipsis };
        _artistText = new TextBlock { FontSize = 13, Foreground = Draw.White(0.6), TextTrimming = TextTrimming.CharacterEllipsis };
        var textStack = new StackPanel { Spacing = 2, VerticalAlignment = VerticalAlignment.Center };
        textStack.Children.Add(_titleText);
        textStack.Children.Add(_artistText);

        var prevButton = MakeIconButton("M14,0 L4,8 L14,16 Z M1,0 H4 V16 H1 Z", () => _ = _media.PreviousAsync());
        _playButton = MakeIconButton("M2,0 L15,8 L2,16 Z", () => _ = _media.PlayPauseAsync());
        var nextButton = MakeIconButton("M0,0 L10,8 L0,16 Z M11,0 H14 V16 H11 Z", () => _ = _media.NextAsync());
        var controls = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 18, VerticalAlignment = VerticalAlignment.Center };
        controls.Children.Add(prevButton);
        controls.Children.Add(_playButton);
        controls.Children.Add(nextButton);

        var topRow = new Grid { ColumnDefinitions = new ColumnDefinitions("Auto,*,Auto") };
        Grid.SetColumn(thumbBorder, 0);
        Grid.SetColumn(textStack, 1);
        Grid.SetColumn(controls, 2);
        textStack.Margin = new Thickness(12, 0);
        topRow.Children.Add(thumbBorder);
        topRow.Children.Add(textStack);
        topRow.Children.Add(controls);

        _seekBar = new SeekBarControl();
        _seekBar.SeekRequested += fraction =>
        {
            if (_media.Duration > 0) _ = _media.SeekAsync(fraction * _media.Duration);
        };
        _seekBar.DragChanged += dragging =>
        {
            _seekDragging = dragging;
            if (dragging) _dragFraction = _seekBar.DragProgress;
        };
        _elapsedText = new TextBlock { FontSize = 12, Foreground = Draw.White(0.55), Width = 44 };
        _remainingText = new TextBlock { FontSize = 12, Foreground = Draw.White(0.55), Width = 44, TextAlignment = TextAlignment.Right };
        var seekRow = new Grid { ColumnDefinitions = new ColumnDefinitions("Auto,*,Auto"), Margin = new Thickness(0, 8, 0, 0) };
        Grid.SetColumn(_elapsedText, 0);
        Grid.SetColumn(_seekBar, 1);
        Grid.SetColumn(_remainingText, 2);
        seekRow.Children.Add(_elapsedText);
        seekRow.Children.Add(_seekBar);
        seekRow.Children.Add(_remainingText);

        var cardStack = new StackPanel();
        cardStack.Children.Add(topRow);
        cardStack.Children.Add(seekRow);
        _card = new Border
        {
            Child = cardStack,
            Width = 380,
            Padding = new Thickness(16),
            CornerRadius = new CornerRadius(20),
            Background = new SolidColorBrush(Avalonia.Media.Color.FromArgb(36, 255, 255, 255)),
            BorderBrush = new SolidColorBrush(Avalonia.Media.Color.FromArgb(40, 255, 255, 255)),
            BorderThickness = new Thickness(1),
        };

        var mainStack = new StackPanel
        {
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Center,
            Spacing = 18,
        };
        _clock.HorizontalAlignment = HorizontalAlignment.Center;
        _visualizer.HorizontalAlignment = HorizontalAlignment.Center;
        _artBorder.HorizontalAlignment = HorizontalAlignment.Center;
        _lyricsControl.HorizontalAlignment = HorizontalAlignment.Center;
        _card.HorizontalAlignment = HorizontalAlignment.Center;
        mainStack.Children.Add(_clock);
        mainStack.Children.Add(_visualizer);
        mainStack.Children.Add(_artBorder);
        mainStack.Children.Add(_lyricsControl);
        mainStack.Children.Add(_card);

        var root = new Grid();
        root.Children.Add(_glow);
        root.Children.Add(mainStack);
        Content = root;

        KeyDown += (_, e) =>
        {
            if (e.Key == Key.Escape) HideNight();
        };

        _frameTimer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(16) };
        _frameTimer.Tick += (_, _) => OnFrame();
        _store.PropertyChanged += (_, _) => Dispatcher.UIThread.Post(ApplySettingsVisibility);
        _media.PropertyChanged += (_, _) => Dispatcher.UIThread.Post(RefreshTrackUi);
        ApplySettingsVisibility();
        RefreshTrackUi();
    }

    private Button MakeIconButton(string pathData, Action onClick)
    {
        var path = new Avalonia.Controls.Shapes.Path
        {
            Data = Geometry.Parse(pathData),
            Fill = Brushes.White,
            Width = 16,
            Height = 16,
            Stretch = Stretch.Uniform,
        };
        var button = new Button
        {
            Content = path,
            Background = Brushes.Transparent,
            BorderThickness = new Thickness(0),
            Padding = new Thickness(6),
            Cursor = new Cursor(StandardCursorType.Hand),
        };
        button.Click += (_, _) => onClick();
        return button;
    }

    public void ShowNight()
    {
        if (IsShown) return;
        var s = _store.Settings;
        var screen = (s.MonitorIndex >= 0 && s.MonitorIndex < Screens.All.Count)
            ? Screens.All[s.MonitorIndex]
            : Screens.Primary ?? Screens.All[0];
        Position = new PixelPoint(screen.Bounds.X, screen.Bounds.Y);
        Width = screen.Bounds.Width;
        Height = screen.Bounds.Height;
        Show();
        WindowState = WindowState.FullScreen;
        IsShown = true;
        Fade(to: 1);
        _frameTimer.Start();
        Activate();
    }

    public void HideNight()
    {
        if (!IsShown) return;
        IsShown = false;
        _frameTimer.Stop();
        Fade(to: 0, onDone: () =>
        {
            WindowState = WindowState.Normal;
            Hide();
        });
    }

    public void ToggleNight()
    {
        if (IsShown) HideNight();
        else ShowNight();
    }

    private void Fade(double to, Action? onDone = null)
    {
        _fadeTimer?.Dispose();
        double from = Opacity;
        var start = DateTimeOffset.UtcNow;
        const double duration = 0.45;
        _fadeTimer = new Timer(_ =>
        {
            double p = Math.Min(1, (DateTimeOffset.UtcNow - start).TotalSeconds / duration);
            Dispatcher.UIThread.Post(() =>
            {
                Opacity = from + (to - from) * p;
                if (p >= 1)
                {
                    _fadeTimer?.Dispose();
                    _fadeTimer = null;
                    onDone?.Invoke();
                }
            });
        }, null, 0, 16);
    }

    private void OnFrame()
    {
        _tick++;
        _glow.InvalidateVisual();
        _visualizer.InvalidateVisual();
        _lyricsControl.InvalidateVisual();
        if (_tick % 4 == 0) _clock.InvalidateVisual();
        if (_tick % 6 == 0) _lyrics.Update(_media.SmoothPosition); // ~10 Hz
        UpdateSeekUi();
    }

    private void UpdateSeekUi()
    {
        double duration = _media.Duration;
        double position = _seekDragging ? _dragFraction * duration : _media.SmoothPosition;
        _seekBar.Progress = duration > 0 ? Math.Clamp(position / duration, 0, 1) : 0;
        _seekBar.Accent = _media.Accent;
        _seekBar.InvalidateVisual();
        _elapsedText.Text = FormatTime(position);
        _remainingText.Text = duration > 0 ? "-" + FormatTime(Math.Max(0, duration - position)) : "0:00";
    }

    private void RefreshTrackUi()
    {
        var track = _media.CurrentTrack;
        _titleText.Text = track.Title;
        _artistText.Text = track.Artist;
        if (_playButton.Content is Avalonia.Controls.Shapes.Path playPath)
            playPath.Data = Geometry.Parse(_media.IsPlaying
                ? "M1,0 H6 V16 H1 Z M10,0 H15 V16 H10 Z"
                : "M2,0 L15,8 L2,16 Z");
        _artBorder.BoxShadow = new BoxShadows(new BoxShadow
        {
            OffsetX = 0, OffsetY = 10, Blur = 28, Spread = 0,
            Color = Draw.ToColor(_media.Accent.WithAlpha(0.35)),
        });
        UpdateSeekUi();
    }

    public void SetArtwork(Bitmap? bitmap)
    {
        _artImage.Source = bitmap;
        _thumb.Source = bitmap;
        _artPlaceholder.IsVisible = bitmap == null;
    }

    private void ApplySettingsVisibility()
    {
        var s = _store.Settings;
        _clock.IsVisible = s.ShowClock;
        _visualizer.IsVisible = s.ShowVisualizer;
        _lyricsControl.IsVisible = s.ShowLyrics;
        _artBorder.IsVisible = s.ShowAlbumArt;
    }

    public static string FormatTime(double seconds)
    {
        if (!double.IsFinite(seconds) || seconds < 0) seconds = 0;
        int total = (int)Math.Round(seconds);
        return $"{total / 60}:{total % 60:D2}";
    }

    public void DisposeWindow()
    {
        _frameTimer.Stop();
        _fadeTimer?.Dispose();
    }
}
