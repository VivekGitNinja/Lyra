# Lyra 🌙

A free, open-source **night-setup music experience for macOS** — inspired by the "best night setup" reel (the Needle app). Lyra turns your Mac into a dark, minimal stage for your music: a full-screen night mode with a big clock, album art, a choice of audio visualizers, lyrics in multiple styles, ambience light, and a glass now-playing widget.

> **Lyra is free and open source (MIT).** It is an original implementation written from scratch — no code or assets from the paid Needle app ($11.99) were used.

## What it looks like

- **Full-screen night mode** — pure black, above all other windows. A large clock at the top (`00:46`, date above it like `Fri 13 Nov`), big album art, a visualizer in the centre, lyrics below, and a small glass now-playing card at the bottom. The whole scene crossfades and slides when the track changes; the window fades in and out.
- **Visualizers (5 styles)** — Radial (thin white bars radiating in an arc), Bars (bottom spectrum bars), Wave (a flowing waveform), Circle (a full 360° ring of bars), and Particles (floating glowing particles). All driven by real-time system-audio analysis (CoreAudio tap + FFT) and pulsing with the beat in Music Sync mode.
- **Lyrics (4 styles)** — Constellation (words as stars connected by lines, the sung word large and glowing), Karaoke (words light up as they are sung), Fade (lines crossfade smoothly), and Typewriter (the line types itself out in time with the music). Synced word-by-word lyrics come from the free [LRCLIB](https://lrclib.net) API (no key needed).
- **Glow & ambience (5 effects)** — Edge Glow (soft white glow on the frame), **Ambience Light** (the whole screen bathed in the album's colours bleeding in from the edges), Beat Glow (the frame pulses with every beat), Gradient Flow (colours flow around the frame), and Rainbow (slow spectrum cycling).
- **Now-playing widget** — artwork thumbnail, track title, artist, a seekable progress bar (elapsed / remaining time, moving smoothly), and prev / play-pause / next buttons. Works with **Spotify** and **Apple Music**.
- **Menu-bar app** — a moon icon in the menu bar to show/hide night mode. **⌃⌘N** (Control + Command + N) toggles it from anywhere. Esc closes the night window.

## Settings

- Show/hide the clock, visualizer, lyrics, and album art
- Visualizer style (Radial / Bars / Wave / Circle / Particles), lyric style (Constellation / Karaoke / Fade / Typewriter)
- Glow effect (Edge Glow / Ambience Light / Beat Glow / Gradient Flow / Rainbow), glow on/off, glow intensity, gradient colours (1 or 2)
- Visualizer animation (Default / Music Sync / Idle / None), animation speed (Slow / Normal / Fast)
- Which display the night mode appears on
- Show in Dock, launch at login

## Requirements

- A Mac with **macOS 14 or later** (Apple silicon recommended)
- **Xcode 15 or later** (free from the Mac App Store)
- Spotify and/or Apple Music for playback (the app reads the current track via AppleScript)

## Build & run

```bash
git clone https://github.com/VivekGitNinja/Lyra.git
cd Lyra
open Lyra.xcodeproj
```

1. In Xcode, select the **Lyra** scheme and **My Mac** as the destination.
2. Press **⌘R** to build and run.
3. On first launch, allow the **Automation** permission prompt for Spotify / Apple Music. Play something — the glow appears.
4. Click the moon icon in the menu bar (or press **⌃⌘N**) to show night mode. Press **Esc** to hide it.

> **First launch:** this build is not signed with an Apple Developer ID, so macOS will block it the first time. Right-click the app → **Open**, or go to **System Settings → Privacy & Security → Open Anyway**.

## How it works

| Piece | Implementation |
|---|---|
| Audio analysis | CoreAudio HAL output-device tap → vDSP FFT (48 log-spaced bands) → spectral-flux beat detection. No microphone access; nothing is recorded. |
| Lyrics | LRCLIB free API, LRC parsing with word timings interpolated by word length. |
| Now playing | AppleScript to Spotify / Apple Music (track, artist, album, artwork, position, play/pause/skip/seek). |
| Visuals | SwiftUI `Canvas` — radial bars, constellation node graph, layered-stroke edge glow. |
| Hotkey | Carbon `RegisterEventHotKey` (⌃⌘N), no Accessibility permission needed. |
| Launch at login | `SMAppService` (macOS 13+). |

## Honest note

This code was written and statically validated on a Linux machine, which cannot compile or run macOS apps — **no Xcode build/run test was possible here**. The first real build must happen on a Mac. If Xcode reports an error, please open an issue with the error text and it will be fixed.

## License

MIT — free to use, modify and share. See [LICENSE](LICENSE).
