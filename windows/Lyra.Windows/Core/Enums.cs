namespace Lyra.Windows.Core;

/// <summary>How the visualizer animates.</summary>
public enum AnimationMode
{
    Default,
    MusicSync,
    Idle,
    None,
}

/// <summary>Which visualizer is shown in night mode.</summary>
public enum VisualizerStyle
{
    Radial,
    Bars,
    Wave,
    Circle,
    Particles,
    MirrorBars,
    SpectrumRing,
    Aurora,
    Starfield,
    VuArcs,
}

/// <summary>How visualizers are coloured.</summary>
public enum VisualizerColorMode
{
    Mono,
    Album,
    Gradient,
    Rainbow,
}

/// <summary>Which lyric presentation is shown in night mode.</summary>
public enum LyricStyle
{
    Constellation,
    Karaoke,
    Fade,
    Typewriter,
    Bounce,
    Ticker,
}

/// <summary>Which glow / ambience effect wraps the night-mode window.</summary>
public enum GlowEffect
{
    EdgeGlow,
    Ambience,
    BeatGlow,
    GradientFlow,
    Rainbow,
    Aurora,
    Starlight,
    PulseRings,
    Meteor,
    Fireflies,
}

/// <summary>How fast animations run across the app.</summary>
public enum AnimationSpeed
{
    Slow,
    Normal,
    Fast,
}

/// <summary>Clock presentation in night mode.</summary>
public enum ClockStyle
{
    Digital,
    Analog,
    Minimal,
}

/// <summary>One-tap combinations of visualizer + glow + lyrics + speed.</summary>
public enum LyraScene
{
    Chill,
    Party,
    Focus,
    Sleep,
}

/// <summary>Display names mirroring the macOS app.</summary>
public static class EnumNames
{
    public static string Display(AnimationMode m) => m switch
    {
        AnimationMode.Default => "Default",
        AnimationMode.MusicSync => "Music Sync",
        AnimationMode.Idle => "Idle",
        AnimationMode.None => "None",
        _ => m.ToString(),
    };

    public static string Display(VisualizerStyle s) => s switch
    {
        VisualizerStyle.Radial => "Radial",
        VisualizerStyle.Bars => "Bars",
        VisualizerStyle.Wave => "Wave",
        VisualizerStyle.Circle => "Circle",
        VisualizerStyle.Particles => "Particles",
        VisualizerStyle.MirrorBars => "Mirror Bars",
        VisualizerStyle.SpectrumRing => "Spectrum Ring",
        VisualizerStyle.Aurora => "Aurora",
        VisualizerStyle.Starfield => "Starfield",
        VisualizerStyle.VuArcs => "VU Arcs",
        _ => s.ToString(),
    };

    public static string Display(VisualizerColorMode m) => m switch
    {
        VisualizerColorMode.Mono => "Mono White",
        VisualizerColorMode.Album => "Album Colours",
        VisualizerColorMode.Gradient => "Gradient",
        VisualizerColorMode.Rainbow => "Rainbow",
        _ => m.ToString(),
    };

    public static string Display(LyricStyle s) => s.ToString();

    public static string Display(GlowEffect e) => e switch
    {
        GlowEffect.EdgeGlow => "Edge Glow",
        GlowEffect.Ambience => "Ambience Light",
        GlowEffect.BeatGlow => "Beat Glow",
        GlowEffect.GradientFlow => "Gradient Flow",
        GlowEffect.Rainbow => "Rainbow",
        GlowEffect.Aurora => "Aurora",
        GlowEffect.Starlight => "Starlight",
        GlowEffect.PulseRings => "Pulse Rings",
        GlowEffect.Meteor => "Meteor",
        GlowEffect.Fireflies => "Fireflies",
        _ => e.ToString(),
    };

    public static string Display(AnimationSpeed s) => s.ToString();

    public static string Display(ClockStyle s) => s.ToString();

    public static string Display(LyraScene s) => s.ToString();

    /// <summary>Multiplier applied to time-based motion.</summary>
    public static double TimeScale(this AnimationSpeed s) => s switch
    {
        AnimationSpeed.Slow => 0.5,
        AnimationSpeed.Normal => 1.0,
        AnimationSpeed.Fast => 1.8,
        _ => 1.0,
    };

    /// <summary>Duration used for transitions (seconds).</summary>
    public static double TransitionDuration(this AnimationSpeed s) => s switch
    {
        AnimationSpeed.Slow => 0.6,
        AnimationSpeed.Normal => 0.35,
        AnimationSpeed.Fast => 0.18,
        _ => 0.35,
    };
}
