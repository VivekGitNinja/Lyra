# Nocturne 🌙

A free, open-source **night-setup music experience for macOS** — inspired by the "best night setup" reel (the Needle app). Nocturne turns your Mac into a dark, minimal stage for your music: a full-screen night mode with a big clock, a radial audio visualizer, constellation lyrics, and a glass now-playing widget.

> **Nocturne is free and open source (MIT).** It is an original implementation written from scratch — no code or assets from the paid Needle app ($11.99) were used.

## What it looks like

- **Full-screen night mode** — pure black, above all other windows. A large clock at the top (`00:46`, date above it like `Fri 13 Nov`), a radial visualizer in the centre, constellation lyrics below, and a small glass now-playing card at the bottom.
- **Radial visualizer** — thin white bars radiating in an arc around a circle, driven by real-time system-audio analysis (CoreAudio tap + FFT). They pulse with the beat in Music Sync mode.
- **Constellation lyrics** — the song's lyrics drawn as a star constellation: every word is a node, consecutive words are connected by thin lines, and the word being sung right now is large, bright and glowing while the rest stay small. Synced word-by-word lyrics come from the free [LRCLIB](https://lrclib.net) API (no key needed).
- **Now-playing widget** — artwork thumbnail, track title, artist, a seekable progress bar (elapsed / remaining time), and prev / play-pause / next buttons. Works with **Spotify** and **Apple Music**.
- **Edge glow** — a soft white glow hugging the screen edges, adjustable intensity, 1- or 2-colour gradient.
- **Menu-bar app** — a moon icon in the menu bar to show/hide night mode. **⌃⌘N** (Control + Command + N) toggles it from anywhere. Esc closes the night window.

## Settings

- Show/hide the clock, visualizer, constellation lyrics, and edge glow
- Glow intensity, gradient colours (1 or 2), visualizer animation (Default / Music Sync / Idle / None)
- Which display the night mode appears on
- Show in Dock, launch at login

## Requirements

- A Mac with **macOS 14 or later** (Apple silicon recommended)
- **Xcode 15 or later** (free from the Mac App Store)
- Spotify and/or Apple Music for playback (the app reads the current track via AppleScript)

## Build & run

```bash
git clone https://github.com/VivekGitNinja/Nocturne.git
cd Nocturne
open Nocturne.xcodeproj
```

1. In Xcode, select the **Nocturne** scheme and **My Mac** as the destination.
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
