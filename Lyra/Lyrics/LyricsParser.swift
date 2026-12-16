import Combine
import Foundation

/// One word of a lyric line, with its own (interpolated) timing.
struct LyricWord {
    let text: String
    let startTime: Double
    let endTime: Double
}

/// One synced lyric line. Word timings are interpolated across the line's
/// duration, proportional to each word's length.
struct LyricLine {
    let startTime: Double
    let words: [LyricWord]

    var text: String { words.map { $0.text }.joined(separator: " ") }
}

/// Parses LRC lyrics into lines with word-level timing.
///
/// LRCLIB returns line-level LRC (`[mm:ss.xx]line text`). Words inside a
/// line share the line's time span, split by character length, so the
/// constellation highlight can move word by word.
enum LyricsParser {

    static func parse(lrc: String) -> [LyricLine] {
        let pattern = #"^\[(\d+):(\d+(?:\.\d+)?)\]\s*(.*)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }

        // (startTime, rawText) for every timed line.
        var timed: [(startTime: Double, text: String)] = []
        for rawLine in lrc.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            let range = NSRange(line.startIndex ..< line.endIndex, in: line)
            guard let match = regex.firstMatch(in: line, range: range),
                  match.numberOfRanges == 4,
                  let minRange = Range(match.range(at: 1), in: line),
                  let secRange = Range(match.range(at: 2), in: line),
                  let textRange = Range(match.range(at: 3), in: line) else { continue }
            let minutes = Double(line[minRange]) ?? 0
            let seconds = Double(line[secRange]) ?? 0
            // Strip any enhanced-LRC word tags like <00:12.34>.
            var text = String(line[textRange])
            text = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            text = text.trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty else { continue }
            timed.append((startTime: minutes * 60 + seconds, text: text))
        }

        timed.sort { $0.startTime < $1.startTime }

        var lines: [LyricLine] = []
        for (index, entry) in timed.enumerated() {
            let nextStart = index + 1 < timed.count ? timed[index + 1].startTime : entry.startTime + 4.0
            let lineDuration = max(0.5, nextStart - entry.startTime)
            let words = entry.text.split(separator: " ").map(String.init)
            guard !words.isEmpty else { continue }
            let totalLength = words.reduce(0) { $0 + max(1, $1.count) }
            var cursor = entry.startTime
            var lyricWords: [LyricWord] = []
            for (wordIndex, word) in words.enumerated() {
                let share = lineDuration * Double(max(1, word.count)) / Double(totalLength)
                let wordDuration = max(0.12, share)
                let end = wordIndex == words.count - 1 ? entry.startTime + lineDuration : cursor + wordDuration
                lyricWords.append(LyricWord(text: word, startTime: cursor, endTime: end))
                cursor += wordDuration
            }
            lines.append(LyricLine(startTime: entry.startTime, words: lyricWords))
        }
        return lines
    }
}

/// Holds the parsed lyrics for the current track and tracks which line and
/// word is being sung at a given playback position.
///
/// All @Published updates are performed on the main queue (callers are
/// expected to call `load`/`update`/`clear` from the main queue; the
/// network fetch hops back to the main actor before publishing).
final class LyricsStore: ObservableObject {

    @Published var lines: [LyricLine] = []
    @Published var currentLineIndex = 0
    @Published var currentWordIndex = 0
    @Published var hasLyrics = false

    private var currentTrackIdentity: String?

    func load(for track: Track) {
        guard track.identity != currentTrackIdentity else { return }
        currentTrackIdentity = track.identity
        lines = []
        currentLineIndex = 0
        currentWordIndex = 0
        hasLyrics = false
        let identity = track.identity
        Task {
            guard let lrc = await LRCLIBClient.fetchLyrics(
                trackName: track.title,
                artistName: track.artist,
                albumName: track.album,
                duration: track.duration
            ) else { return }
            let parsed = LyricsParser.parse(lrc: lrc)
            guard !parsed.isEmpty else { return }
            await MainActor.run {
                // Ignore a late response for a track that already changed.
                guard self.currentTrackIdentity == identity else { return }
                self.lines = parsed
                self.hasLyrics = true
                self.update(position: 0)
            }
        }
    }

    /// Call once a second with the current playback position.
    func update(position: Double) {
        guard !lines.isEmpty else { return }
        var lineIndex = 0
        for (i, line) in lines.enumerated() {
            if line.startTime <= position { lineIndex = i } else { break }
        }
        currentLineIndex = lineIndex
        let line = lines[lineIndex]
        var wordIndex = 0
        for (i, word) in line.words.enumerated() {
            if word.startTime <= position { wordIndex = i } else { break }
        }
        currentWordIndex = wordIndex
    }

    func clear() {
        currentTrackIdentity = nil
        lines = []
        currentLineIndex = 0
        currentWordIndex = 0
        hasLyrics = false
    }
}
