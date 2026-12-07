import SwiftUI

/// The night-mode lyrics, in four switchable styles (Settings →
/// "Lyric style"). Every style uses the same synced LRCLIB lyrics and
/// word timing from `LyricsStore`.
struct LyricStylesView: View {

    @ObservedObject var lyrics: LyricsStore
    @ObservedObject var trackPoller: TrackPoller
    @ObservedObject var settings: SettingsStore

    var body: some View {
        switch settings.lyricStyle {
        case .constellation:
            ConstellationLyricsView(lyrics: lyrics, trackPoller: trackPoller)
        case .karaoke:
            KaraokeLyricsView(lyrics: lyrics, trackPoller: trackPoller, settings: settings)
        case .fade:
            FadeLyricsView(lyrics: lyrics, trackPoller: trackPoller, settings: settings)
        case .typewriter:
            TypewriterLyricsView(lyrics: lyrics, trackPoller: trackPoller, settings: settings)
        }
    }
}

/// Karaoke: the current line large in the middle, words already sung in
/// bright white, the word being sung in the album colour and enlarged,
/// words still to come dimmed. Previous / next lines shown quietly.
struct KaraokeLyricsView: View {

    @ObservedObject var lyrics: LyricsStore
    @ObservedObject var trackPoller: TrackPoller
    @ObservedObject var settings: SettingsStore

    var body: some View {
        VStack(spacing: 10) {
            if lyrics.hasLyrics, lyrics.currentLineIndex < lyrics.lines.count {
                let lineIndex = lyrics.currentLineIndex
                let wordIndex = lyrics.currentWordIndex
                let line = lyrics.lines[lineIndex]
                let accent = Color(nsColor: trackPoller.dominantColors.first ?? .white)

                // Previous line, dimmed.
                if lineIndex > 0 {
                    Text(lyrics.lines[lineIndex - 1].text)
                        .font(.system(size: 15, weight: .regular, design: .rounded))
                        .foregroundColor(.white.opacity(0.30))
                        .lineLimit(1)
                }

                // Current line, word by word.
                HStack(spacing: 8) {
                    ForEach(Array(line.words.enumerated()), id: \.offset) { i, word in
                        Text(word.text)
                            .font(.system(
                                size: i == wordIndex ? 32 : 22,
                                weight: i == wordIndex ? .semibold : .regular,
                                design: .rounded
                            ))
                            .foregroundColor(
                                i == wordIndex ? accent
                                : (i < wordIndex ? .white : .white.opacity(0.45))
                            )
                            .scaleEffect(i == wordIndex ? 1.08 : 1.0)
                            .animation(
                                .easeOut(duration: settings.animationSpeed.transitionDuration),
                                value: wordIndex
                            )
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)

                // Next line, dimmed.
                if lineIndex + 1 < lyrics.lines.count {
                    Text(lyrics.lines[lineIndex + 1].text)
                        .font(.system(size: 15, weight: .regular, design: .rounded))
                        .foregroundColor(.white.opacity(0.30))
                        .lineLimit(1)
                }
            } else {
                Text("♪")
                    .font(.system(size: 28))
                    .foregroundColor(.white.opacity(0.4))
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// Fade: one line at a time, crossfading smoothly into the next line as
/// the song moves on, with the current word bright.
struct FadeLyricsView: View {

    @ObservedObject var lyrics: LyricsStore
    @ObservedObject var trackPoller: TrackPoller
    @ObservedObject var settings: SettingsStore

    var body: some View {
        VStack(spacing: 8) {
            if lyrics.hasLyrics, lyrics.currentLineIndex < lyrics.lines.count {
                let lineIndex = lyrics.currentLineIndex
                let wordIndex = lyrics.currentWordIndex
                let line = lyrics.lines[lineIndex]
                let accent = Color(nsColor: trackPoller.dominantColors.first ?? .white)

                HStack(spacing: 8) {
                    ForEach(Array(line.words.enumerated()), id: \.offset) { i, word in
                        Text(word.text)
                            .font(.system(
                                size: i == wordIndex ? 30 : 22,
                                weight: i == wordIndex ? .semibold : .regular,
                                design: .rounded
                            ))
                            .foregroundColor(
                                i == wordIndex ? accent
                                : (i < wordIndex ? .white : .white.opacity(0.5))
                            )
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .id(lineIndex)
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
                .animation(
                    .easeInOut(duration: settings.animationSpeed.transitionDuration * 2),
                    value: lineIndex
                )

                if lineIndex + 1 < lyrics.lines.count {
                    Text(lyrics.lines[lineIndex + 1].text)
                        .font(.system(size: 14, weight: .regular, design: .rounded))
                        .foregroundColor(.white.opacity(0.28))
                        .lineLimit(1)
                        .id(lineIndex)
                        .transition(.opacity)
                        .animation(
                            .easeInOut(duration: settings.animationSpeed.transitionDuration * 2),
                            value: lineIndex
                        )
                }
            } else {
                Text("♪")
                    .font(.system(size: 28))
                    .foregroundColor(.white.opacity(0.4))
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// Typewriter: the current line is typed out letter by letter in time
/// with the music, the word being sung highlighted in the album colour.
struct TypewriterLyricsView: View {

    @ObservedObject var lyrics: LyricsStore
    @ObservedObject var trackPoller: TrackPoller
    @ObservedObject var settings: SettingsStore

    var body: some View {
        TimelineView(.animation) { _ in
            VStack(spacing: 8) {
                if lyrics.hasLyrics, lyrics.currentLineIndex < lyrics.lines.count {
                    let lineIndex = lyrics.currentLineIndex
                    let line = lyrics.lines[lineIndex]
                    // How far through this line the song is (0...1).
                    let nextStart: Double = lineIndex + 1 < lyrics.lines.count
                        ? lyrics.lines[lineIndex + 1].startTime
                        : line.startTime + 4.0
                    let lineDuration = max(0.5, nextStart - line.startTime)
                    let position = trackPoller.smoothPosition()
                    let progress = min(1, max(0, (position - line.startTime) / lineDuration))
                    let fullText = line.text
                    let revealCount = Int(Double(fullText.count) * progress)
                    let revealed = String(fullText.prefix(revealCount))
                    let accent = Color(nsColor: trackPoller.dominantColors.first ?? .white)

                    HStack(spacing: 2) {
                        Text(revealed)
                            .font(.system(size: 30, weight: .semibold, design: .rounded))
                            .foregroundColor(.white)
                        // Caret blinking at the typing point.
                        Text("▍")
                            .font(.system(size: 30, weight: .regular, design: .rounded))
                            .foregroundColor(accent.opacity(0.8))
                            .opacity(progress < 1 ? 1 : 0)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    if lineIndex + 1 < lyrics.lines.count {
                        Text(lyrics.lines[lineIndex + 1].text)
                            .font(.system(size: 14, weight: .regular, design: .rounded))
                            .foregroundColor(.white.opacity(0.28))
                            .lineLimit(1)
                    }
                } else {
                    Text("♪")
                        .font(.system(size: 28))
                        .foregroundColor(.white.opacity(0.4))
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
}
