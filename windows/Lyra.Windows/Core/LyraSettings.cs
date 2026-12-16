using System.Text.Json;
using System.Text.Json.Serialization;

namespace Lyra.Windows.Core;

/// <summary>
/// All user preferences. Pure data + JSON (de)serialization so it can be
/// unit-tested; file persistence lives in <see cref="SettingsStore"/>.
/// Defaults mirror the macOS app.
/// </summary>
public sealed class LyraSettings
{
    public bool ShowClock { get; set; } = true;
    public ClockStyle ClockStyle { get; set; } = ClockStyle.Digital;
    public bool ShowSeconds { get; set; }
    public bool ShowVisualizer { get; set; } = true;
    public bool ShowLyrics { get; set; } = true;
    public bool EdgeGlowEnabled { get; set; } = true;
    public double GlowIntensity { get; set; } = 0.8;
    /// <summary>1 or 2 colours in the edge-glow gradient.</summary>
    public int GradientColorCount { get; set; } = 2;
    public AnimationMode AnimationMode { get; set; } = AnimationMode.MusicSync;
    public VisualizerStyle VisualizerStyle { get; set; } = VisualizerStyle.Radial;
    public VisualizerColorMode VisualizerColorMode { get; set; } = VisualizerColorMode.Album;
    public LyricStyle LyricStyle { get; set; } = LyricStyle.Constellation;
    public GlowEffect GlowEffect { get; set; } = GlowEffect.Ambience;
    public AnimationSpeed AnimationSpeed { get; set; } = AnimationSpeed.Normal;
    public bool ShowAlbumArt { get; set; } = true;
    /// <summary>Sleep timer length in minutes (0 = off).</summary>
    public int SleepTimerMinutes { get; set; }
    /// <summary>Pause the music when the sleep timer fires.</summary>
    public bool SleepPauseMusic { get; set; } = true;
    /// <summary>Monitor index for night mode (-1 = primary).</summary>
    public int MonitorIndex { get; set; } = -1;
    public bool StartWithWindows { get; set; }

    public LyraSettings Clone() => (LyraSettings)MemberwiseClone();

    /// <summary>Applies a one-tap scene (same combos as macOS).</summary>
    public void ApplyScene(LyraScene scene)
    {
        switch (scene)
        {
            case LyraScene.Chill:
                VisualizerStyle = VisualizerStyle.Aurora;
                VisualizerColorMode = VisualizerColorMode.Album;
                GlowEffect = GlowEffect.Aurora;
                LyricStyle = LyricStyle.Constellation;
                AnimationMode = AnimationMode.MusicSync;
                AnimationSpeed = AnimationSpeed.Slow;
                GlowIntensity = 0.75;
                ShowClock = true;
                ShowLyrics = true;
                break;
            case LyraScene.Party:
                VisualizerStyle = VisualizerStyle.SpectrumRing;
                VisualizerColorMode = VisualizerColorMode.Rainbow;
                GlowEffect = GlowEffect.Meteor;
                LyricStyle = LyricStyle.Bounce;
                AnimationMode = AnimationMode.MusicSync;
                AnimationSpeed = AnimationSpeed.Fast;
                GlowIntensity = 1.0;
                ShowClock = true;
                ShowLyrics = true;
                break;
            case LyraScene.Focus:
                VisualizerStyle = VisualizerStyle.Wave;
                VisualizerColorMode = VisualizerColorMode.Mono;
                GlowEffect = GlowEffect.EdgeGlow;
                LyricStyle = LyricStyle.Fade;
                AnimationMode = AnimationMode.Default;
                AnimationSpeed = AnimationSpeed.Normal;
                GlowIntensity = 0.5;
                ShowClock = true;
                ShowLyrics = false;
                break;
            case LyraScene.Sleep:
                VisualizerStyle = VisualizerStyle.Starfield;
                VisualizerColorMode = VisualizerColorMode.Album;
                GlowEffect = GlowEffect.Starlight;
                LyricStyle = LyricStyle.Fade;
                AnimationMode = AnimationMode.Idle;
                AnimationSpeed = AnimationSpeed.Slow;
                GlowIntensity = 0.45;
                ShowClock = true;
                ShowLyrics = true;
                break;
        }
    }

    public void CycleVisualizer()
    {
        var all = Enum.GetValues<VisualizerStyle>();
        int i = Array.IndexOf(all, VisualizerStyle);
        VisualizerStyle = all[(i + 1) % all.Length];
    }

    public void CycleGlowEffect()
    {
        var all = Enum.GetValues<GlowEffect>();
        int i = Array.IndexOf(all, GlowEffect);
        GlowEffect = all[(i + 1) % all.Length];
    }

    // MARK: - JSON

    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        WriteIndented = true,
        Converters = { new JsonStringEnumConverter() },
    };

    public string ToJson() => JsonSerializer.Serialize(this, JsonOptions);

    public static LyraSettings FromJson(string json)
    {
        try
        {
            return JsonSerializer.Deserialize<LyraSettings>(json, JsonOptions) ?? new LyraSettings();
        }
        catch
        {
            return new LyraSettings();
        }
    }
}
