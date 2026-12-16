import SwiftUI

/// The song's lyrics rendered as a constellation: every word is a star,
/// consecutive words are connected by thin lines, and the word being sung
/// right now is large, bright and glowing while the others stay small.
///
/// Word positions are deterministic (seeded by the line's start time and the
/// word index) so the constellation does not jump around while the song plays.
struct ConstellationLyricsView: View {

    @ObservedObject var lyrics: LyricsStore
    @ObservedObject var trackPoller: TrackPoller

    var body: some View {
        Canvas { context, size in
            guard lyrics.hasLyrics,
                  lyrics.currentLineIndex < lyrics.lines.count else { return }
            let line = lyrics.lines[lyrics.currentLineIndex]
            let words = line.words
            guard !words.isEmpty else { return }

            let center = CGPoint(x: size.width / 2, y: size.height / 2 - 10)

            // --- Lay the words out along a flowing constellation path. ---
            // Estimate each word's width at the small font size so the words
            // do not overlap, then centre the whole line on the canvas.
            let smallFont = Font.system(size: 15, weight: .regular, design: .rounded)
            var gap: CGFloat = 34
            var widths = words.map { CGFloat($0.text.count) * 8.5 + 8 }
            var totalWidth = widths.reduce(0, +) + gap * CGFloat(max(0, words.count - 1))
            // Long lines scale down so every star stays on the canvas.
            let available = max(80, size.width - 32)
            if totalWidth > available {
                let scale = available / totalWidth
                widths = widths.map { $0 * scale }
                gap *= scale
                totalWidth = available
            }
            var x = center.x - totalWidth / 2
            var points: [CGPoint] = []
            for (i, word) in words.enumerated() {
                let seed = Int(line.startTime * 1000) + i * 7919
                let jitter = (Double((seed * 2654435761) % 1000) / 1000.0 - 0.5) * 90
                var y = center.y + jitter
                // Pull the currently-sung word towards the centre line.
                if i == lyrics.currentWordIndex {
                    y = center.y + (y - center.y) * 0.25
                }
                points.append(CGPoint(x: x + widths[i] / 2, y: y))
                x += widths[i] + gap
            }

            // --- Thin lines connecting consecutive words. ---
            for i in 0 ..< points.count - 1 {
                var path = Path()
                path.move(to: points[i])
                path.addLine(to: points[i + 1])
                let nearCurrent = abs(i - lyrics.currentWordIndex) <= 1
                context.stroke(
                    path,
                    with: .color(.white.opacity(nearCurrent ? 0.45 : 0.22)),
                    lineWidth: 1
                )
            }

            // --- Stars (nodes) at each word. ---
            for (i, point) in points.enumerated() {
                let isCurrent = i == lyrics.currentWordIndex
                let radius: CGFloat = isCurrent ? 4 : 2
                let circle = Path(ellipseIn: CGRect(
                    x: point.x - radius, y: point.y - radius,
                    width: radius * 2, height: radius * 2
                ))
                context.fill(circle, with: .color(.white.opacity(isCurrent ? 1 : 0.55)))
                if isCurrent {
                    let halo = Path(ellipseIn: CGRect(
                        x: point.x - 10, y: point.y - 10, width: 20, height: 20
                    ))
                    // Halo tinted with the album's dominant colour, if known.
                    let haloColor = trackPoller.dominantColors.first ?? .white
                    context.fill(halo, with: .color(Color(nsColor: haloColor).opacity(0.22)))
                }
            }

            // --- The words themselves. ---
            for (i, word) in words.enumerated() {
                let isCurrent = i == lyrics.currentWordIndex
                let font: Font = isCurrent
                    ? .system(size: 34, weight: .semibold, design: .rounded)
                    : smallFont
                let color: Color = isCurrent ? .white : .white.opacity(0.5)
                // Current word sits just above its star so it stays readable.
                let offset: CGFloat = isCurrent ? 30 : 0
                let point = CGPoint(x: points[i].x, y: points[i].y - offset)
                context.draw(
                    Text(word.text).font(font).foregroundColor(color),
                    at: point,
                    anchor: .center
                )
            }

            // --- Next line, dimmed, as a quiet preview. ---
            let nextIndex = lyrics.currentLineIndex + 1
            if nextIndex < lyrics.lines.count {
                let nextText = lyrics.lines[nextIndex].text
                context.draw(
                    Text(nextText)
                        .font(.system(size: 13, weight: .regular, design: .rounded))
                        .foregroundColor(.white.opacity(0.28)),
                    at: CGPoint(x: center.x, y: size.height - 18),
                    anchor: .center
                )
            }
        }
    }
}
