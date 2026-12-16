# Lyra

[![CI](https://github.com/VivekGitNinja/Lyra/actions/workflows/ci.yml/badge.svg)](https://github.com/VivekGitNinja/Lyra/actions/workflows/ci.yml)
[![Release](https://github.com/VivekGitNinja/Lyra/actions/workflows/release.yml/badge.svg)](https://github.com/VivekGitNinja/Lyra/actions/workflows/release.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

**The best night setup for your music — free and open source, for macOS and Windows.**

Lyra turns your screen into a dark, minimal stage: a full-screen night mode
with a big clock, album art, ten audio visualizers, word-by-word lyrics, and
ambience light that breathes with the beat. Named for the constellation
Lyra and its brightest star, Vega.

🌐 **Website + live playground:** https://vivekgitninja.github.io/Lyra/

## Download

### macOS 14+ — easiest install (recommended)

Open Terminal and paste this one line. It downloads Lyra, installs it to
Applications, and opens it — no Gatekeeper warning:

```bash
curl -fsSL https://raw.githubusercontent.com/VivekGitNinja/Lyra/main/scripts/install.sh | bash
```

Downloads made with curl do not carry the quarantine flag browsers add,
so macOS does not block the app. To pin a version:
`LYRA_VERSION=v3.0.1 bash install.sh` (see `scripts/install.sh`).

### macOS — DMG install

1. Download `Lyra-macOS.dmg` from [GitHub Releases](https://github.com/VivekGitNinja/Lyra/releases/latest), open it, and drag Lyra to Applications.
2. Open Lyra once. If macOS says it could not verify the app, click **Done** (not Move to Bin).
3. **macOS 15 (Sequoia) / 26 and later:** open **System Settings → Privacy & Security**, scroll to Security, click **Open Anyway** next to Lyra, and confirm. Lyra opens and never asks again.
   **macOS 14 (Sonoma):** right-click (Control-click) Lyra.app → Open → Open.
4. Terminal alternative (any macOS version):
   `xattr -dr com.apple.quarantine /Applications/Lyra.app` — then open Lyra.

The DMG also contains a "First Launch — Read Me.txt" with these steps.

### Windows 10 (19041+) / 11

Download `Lyra-Windows.zip` from [GitHub Releases](https://github.com/VivekGitNinja/Lyra/releases/latest), unzip, and run `Lyra.Windows.exe` (self-contained, nothing else to install).

Every release ships SHA-256 checksums, built automatically by GitHub
Actions from the tagged source. An optional paid upgrade for silent
DMG installs is documented in [docs/NOTARIZATION.md](docs/NOTARIZATION.md);
the free routes above are complete without it.

## Features

- **Night mode** — borderless full-screen stage: clock (digital / analog /
  minimal, optional seconds), album art with dominant-colour shadow, glass
  now-playing card with drag-to-seek.
- **10 visualizers** — Radial, Bars (falling peak caps), Wave, Circle,
  Particles, Mirror Bars, Spectrum Ring, Aurora, Starfield (shooting stars
  on the beat), VU Arcs — driven by a real 48-band FFT spectrum with
  spectral-flux beat detection, in Mono / Album / Gradient / Rainbow
  colour modes.
- **10 glow effects** — Edge Glow, Ambience Light, Beat Glow, Gradient
  Flow, Rainbow, Aurora, Starlight, Pulse Rings, Meteor, Fireflies —
  tinted by your album art's dominant colours.
- **6 lyric styles** — Constellation (words as stars), Karaoke (the sung
  word fills with colour), Fade, Typewriter, Bounce, Ticker. Synced
  lyrics from the free [LRCLIB](https://lrclib.net) API with per-word
  timing.
- **Scenes** — Chill, Party, Focus, Sleep: one tap sets visualizer, glow,
  lyrics, speed and clock together.
- **Sleep timer** — fade out after 15/30/45/60 minutes, optionally pausing
  the music.
- **Playback control** — Spotify & Apple Music on macOS; every media
  player on Windows (system media session).
- **Global hotkeys** — toggle night mode, play/pause, skip, cycle
  visualizer/glow from anywhere.
- **Privacy** — audio is analysed locally from your output device
  (CoreAudio tap / WASAPI loopback). No microphone, no recording, no
  accounts, no tracking.

| Action | macOS | Windows |
|---|---|---|
| Toggle night mode | ⌃⌘N | Ctrl+Win+N |
| Play / pause | ⌃⌘Space | Ctrl+Win+Space |
| Previous / next | ⌃⌘← / ⌃⌘→ | Ctrl+Win+← / → |
| Cycle visualizer | ⌃⌘V | Ctrl+Win+V |
| Cycle glow | ⌃⌘G | Ctrl+Win+G |

## How it works

```
Music app ──▶ metadata (AppleScript / Windows media session)
Output device ──▶ audio tap ──▶ FFT (48 bands) ──▶ beat detector ──▶ visualizers + glow
Track identity ──▶ LRCLIB ──▶ synced lyrics ──▶ word-timed lyric styles
Artwork ──▶ dominant-colour extraction ──▶ glow tint + album colour mode
```

- **macOS:** SwiftUI + AppKit menu-bar app. CoreAudio process tap → vDSP
  FFT → spectral-flux beat detection. Carbon global hotkeys. SMAppService
  launch-at-login.
- **Windows:** Avalonia UI (C# / .NET 8) tray app. WASAPI loopback →
  radix-2 FFT → same beat detection. System Media Transport Controls for
  now playing and transport.

## Build from source

### macOS (Xcode 15+)

```bash
git clone https://github.com/VivekGitNinja/Lyra.git
cd Lyra && open Lyra.xcodeproj   # then ⌘R
```

Run the tests with ⌘U, or:

```bash
xcodebuild test -project Lyra.xcodeproj -scheme Lyra -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO
```

### Windows (.NET 8 SDK)

```bash
git clone https://github.com/VivekGitNinja/Lyra.git
cd Lyra
dotnet run --project windows/Lyra.Windows
dotnet test windows/Lyra.Windows.Tests
```

## Releases

Pushing a `v*` tag builds both apps on GitHub Actions (macOS DMG +
Windows ZIP + checksums) and publishes a GitHub Release. The macOS
pipeline is ready to sign with a Developer ID and notarize: if the
`MACOS_CERTIFICATE_BASE64` / `APPLE_TEAM_ID` / notary secrets are ever
configured it signs, notarizes, staples and verifies with `spctl`;
without them it ships a correctly ad-hoc signed universal build and the
release notes lead with the curl installer above. See
[docs/NOTARIZATION.md](docs/NOTARIZATION.md) for the optional setup.

## License

MIT — see [LICENSE](LICENSE). Lyra is an original implementation, not
affiliated with any commercial app. Lyrics come from the free LRCLIB API.
