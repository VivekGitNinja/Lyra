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
        case .bounce:
            BounceLyricsView(lyrics: lyrics, trackPoller: trackPoller, settings: settings)
        case .ticker:
            TickerLyricsView(lyrics: lyrics, trackPoller: trackPoller, settings: settings)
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

                // Current line, word by word. The word being sung fills
                // with the accent colour as its time passes (true karaoke).
                TimelineView(.periodic(from: .now, by: 0.05)) { _ in
                    HStack(spacing: 8) {
                        ForEach(Array(line.words.enumerated()), id: \.offset) { i, word in
                            if i == wordIndex {
                                let span = max(0.05, word.endTime - word.startTime)
                                let fill = min(1, max(0, (trackPoller.smoothPosition() - word.startTime) / span))
                                Text(word.text)
                                    .font(.system(size: 32, weight: .semibold, design: .rounded))
                                    .foregroundColor(.white.opacity(0.45))
                                    .overlay(alignment: .leading) {
                                        Text(word.text)
                                            .font(.system(size: 32, weight: .semibold, design: .rounded))
                                            .foregroundColor(accent)
                                            .mask(alignment: .leading) {
                                                GeometryReader { geo in
                                                    Rectangle().frame(width: geo.size.width * fill)
                                                }
                                            }
                                    }
                                    .scaleEffect(1.08)
                            } else {
                                Text(word.text)
                                    .font(.system(size: 22, weight: .regular, design: .rounded))
                                    .foregroundColor(i < wordIndex ? .white : .white.opacity(0.45))
                            }
                        }
                    }
                    .animation(
                        .easeOut(duration: settings.animationSpeed.transitionDuration),
                        value: wordIndex
                    )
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


/// Bounce: words spring up one by one as they are sung, the current word
/// leaping highest — a playful, party-ready lyric style.
struct BounceLyricsView: View {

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

                HStack(spacing: 9) {
                    ForEach(Array(line.words.enumerated()), id: \.offset) { i, word in
                        Text(word.text)
                            .font(.system(
                                size: i == wordIndex ? 34 : 23,
                                weight: i == wordIndex ? .bold : .regular,
                                design: .rounded
                            ))
                            .foregroundColor(
                                i == wordIndex ? accent
                                : (i < wordIndex ? .white : .white.opacity(0.45))
                            )
                            .offset(y: i == wordIndex ? -14 : (i < wordIndex ? -3 : 0))
                            .scaleEffect(i == wordIndex ? 1.12 : 1.0)
                            .shadow(
                                color: i == wordIndex ? accent.opacity(0.55) : .clear,
                                radius: 12
                            )
                            .animation(
                                .spring(response: 0.32, dampingFraction: 0.55),
                                value: wordIndex
                            )
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)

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

/// Ticker: the current line scrolls smoothly from right to left like a
/// news ticker, timed so the sung word crosses the centre marker.
struct TickerLyricsView: View {

    @ObservedObject var lyrics: LyricsStore
    @ObservedObject var trackPoller: TrackPoller
    @ObservedObject var settings: SettingsStore

    var body: some View {
        TimelineView(.animation) { _ in
            VStack(spacing: 10) {
                if lyrics.hasLyrics, lyrics.currentLineIndex < lyrics.lines.count {
                    let lineIndex = lyrics.currentLineIndex
                    let line = lyrics.lines[lineIndex]
                    let accent = Color(nsColor: trackPoller.dominantColors.first ?? .white)
                    let nextStart: Double = lineIndex + 1 < lyrics.lines.count
                        ? lyrics.lines[lineIndex + 1].startTime
                        : line.startTime + 4.0
                    let lineDuration = max(0.5, nextStart - line.startTime)
                    let progress = min(1, max(0, (trackPoller.smoothPosition() - line.startTime) / lineDuration))

                    GeometryReader { geo in
                        // Estimate the line's pixel width at 30pt rounded.
                        let textWidth = CGFloat(line.text.count) * 17 + 40
                        let travel = geo.size.width + textWidth
                        let x = geo.size.width - travel * CGFloat(progress)
                        ZStack {
                            // Centre marker the sung word crosses.
                            Rectangle()
                                .fill(accent.opacity(0.5))
                                .frame(width: 2, height: 46)
                                .position(x: geo.size.width / 2, y: geo.size.height / 2)
                            Text(line.text)
                                .font(.system(size: 30, weight: .semibold, design: .rounded))
                                .foregroundColor(.white)
                                .lineLimit(1)
                                .fixedSize()
                                .position(x: x + textWidth / 2, y: geo.size.height / 2)
                        }
                    }
                    .frame(height: 54)
                    .clipped()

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
