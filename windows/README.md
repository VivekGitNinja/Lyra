# Lyra for Windows

The night-setup music experience, natively on Windows. Lyra sits in your
system tray and turns your screen into a calm night display: a big clock,
your album art glowing in its own colours, ten audio visualizers, synced
lyrics in six styles, and ten ambience effects — all driven by whatever
is playing in Spotify, your browser, or any app that reports to Windows
media controls.

This is the Windows counterpart of [Lyra for macOS](../README.md) and
aims for full feature parity.

## Requirements

- Windows 10 version 19041 (May 2020 Update) or later, or Windows 11
- x64 processor
- For building from source: .NET 8 SDK

## Features

- **System tray app** — no main window; everything from the tray menu
  (Show/Hide Night Mode, transport controls, scenes, sleep timer,
  settings, updates, quit). Clicking the tray icon toggles night mode.
- **Night mode** — borderless full-screen on the monitor you choose,
  fades in and out, `Esc` hides it. Big clock (Digital / Analog /
  Minimal, optional seconds), album art with a dominant-colour glow,
  and a glass now-playing card with a draggable seek bar.
- **Now playing via Windows media controls (SMTC)** — works with
  Spotify, browsers, and any app that publishes a media session.
  Play/pause, next/previous, and seek included.
- **10 visualizers** — Radial, Bars (falling peak caps), Wave, Circle,
  Particles, Mirror Bars, Spectrum Ring, Aurora, Starfield (shooting
  star on beats), VU Arcs. Colour modes: Mono White, Album Colours,
  Gradient, Rainbow. Animation modes: Music Sync / Default / Idle /
  None, with Slow / Normal / Fast speeds.
- **Real audio analysis** — WASAPI loopback capture of what you hear
  (no microphone, nothing recorded), a 2048-point FFT into 48
  log-spaced bands, and a spectral-flux beat detector. If loopback is
  unavailable, visualizers fall back to a gentle idle animation.
- **10 glow effects** — Edge Glow, Ambience Light, Beat Glow, Gradient
  Flow, Rainbow, Aurora, Starlight, Pulse Rings, Meteor, Fireflies,
  with adjustable intensity and 1–2 gradient colours.
- **Synced lyrics from LRCLIB** — word-level timing with six styles:
  Constellation, Karaoke, Fade, Typewriter, Bounce, Ticker.
- **Scenes** — Chill, Party, Focus, Sleep: one tap applies a full
  visualizer + glow + lyrics + speed combination.
- **Sleep timer** — 15/30/45/60 minutes; fades night mode out and can
  pause the music.
- **Global hotkeys** — `Ctrl+Win+N` night mode, `Ctrl+Win+Space`
  play/pause, `Ctrl+Win+←/→` previous/next, `Ctrl+Win+V` cycle
  visualizer, `Ctrl+Win+G` cycle glow.
- **Settings** — everything above plus monitor picker and
  start-with-Windows; saved to `%APPDATA%\Lyra\settings.json`.
- **Update checker** — checks GitHub releases for a newer version.

## Build from source

```powershell
cd windows\Lyra.Windows
dotnet build -c Release
```

Run the tests (pure-logic tests; they run on any OS):

```powershell
cd windows\Lyra.Windows.Tests
dotnet test -c Release
```

Publish a framework-dependent build (needs the .NET 8 runtime on the
target machine):

```powershell
dotnet publish windows\Lyra.Windows -c Release -r win-x64 --self-contained false
```

Publish a single self-contained executable (no runtime needed):

```powershell
dotnet publish windows\Lyra.Windows -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true
```

## A note on verification

This Windows app was written and compiled on Linux (the project targets
`net8.0-windows10.0.19041.0` with `EnableWindowsTargeting`, so it builds
anywhere), and its logic tests run cross-platform. The GUI itself —
tray icon, SMTC sessions, WASAPI loopback, hotkeys — can only run on
Windows, so it is verified by CI on a Windows runner rather than by
hand here. If something misbehaves on your machine, please open an
issue with your Windows version and the media app you were using.

## Credits

Lyrics by [LRCLIB](https://lrclib.net). Built with
[Avalonia UI](https://avaloniaui.net) and
[NAudio](https://github.com/naudio/NAudio). Free and open source,
same licence as the rest of Lyra.
