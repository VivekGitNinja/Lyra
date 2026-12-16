import SwiftUI

/// The clock at the top of the night-mode window, in three styles
/// (Settings → "Clock style"):
/// - Digital: date above ("Fri 13 Nov"), large time below ("00:46"),
///   crossfading each minute, optional seconds.
/// - Analog: a minimal round face with hour/minute/second hands and a
///   small digital readout beneath.
/// - Minimal: just the time, very large and thin, nothing else.
struct ClockView: View {

    @ObservedObject var settings: SettingsStore

    var body: some View {
        switch settings.clockStyle {
        case .digital:
            DigitalClockView(showSeconds: settings.showSeconds)
        case .analog:
            AnalogClockView(showSeconds: settings.showSeconds)
        case .minimal:
            MinimalClockView(showSeconds: settings.showSeconds)
        }
    }
}

private struct DigitalClockView: View {

    let showSeconds: Bool

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE d MMM"
        return formatter
    }()

    var body: some View {
        TimelineView(.periodic(from: .now, by: showSeconds ? 0.25 : 1)) { timeline in
            let date = timeline.date
            let timeText = Self.timeString(for: date, showSeconds: showSeconds)
            VStack(spacing: 2) {
                Text(Self.dateFormatter.string(from: date))
                    .font(.system(size: 20, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.65))
                    .tracking(2)
                Text(timeText)
                    .font(.system(size: 110, weight: .thin, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    // New identity each minute → crossfade on change
                    // (seconds tick without crossfading every second).
                    .id(String(timeText.prefix(5)))
                    .transition(.opacity)
                    .animation(.easeInOut(duration: 0.6), value: String(timeText.prefix(5)))
            }
        }
    }

    static func timeString(for date: Date, showSeconds: Bool) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = showSeconds ? "HH:mm:ss" : "HH:mm"
        return formatter.string(from: date)
    }
}

private struct MinimalClockView: View {

    let showSeconds: Bool

    var body: some View {
        TimelineView(.periodic(from: .now, by: showSeconds ? 0.25 : 1)) { timeline in
            Text(DigitalClockView.timeString(for: timeline.date, showSeconds: showSeconds))
                .font(.system(size: 150, weight: .ultraLight, design: .rounded))
                .foregroundColor(.white.opacity(0.92))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
    }
}

private struct AnalogClockView: View {

    let showSeconds: Bool

    var body: some View {
        TimelineView(.animation) { timeline in
            let date = timeline.date
            let calendar = Calendar.current
            let hour = Double(calendar.component(.hour, from: date) % 12)
            let minute = Double(calendar.component(.minute, from: date))
            let second = Double(calendar.component(.second, from: date))
                + Double(calendar.component(.nanosecond, from: date)) / 1_000_000_000

            VStack(spacing: 10) {
                Canvas { context, size in
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let radius = min(size.width, size.height) / 2 - 4

                    // Face ring.
                    let face = Path(ellipseIn: CGRect(
                        x: center.x - radius, y: center.y - radius,
                        width: radius * 2, height: radius * 2
                    ))
                    context.stroke(face, with: .color(.white.opacity(0.25)), lineWidth: 1.5)

                    // Hour ticks.
                    for tick in 0 ..< 12 {
                        let angle = Double(tick) / 12 * 2 * .pi - .pi / 2
                        let outer = CGPoint(
                            x: center.x + cos(angle) * radius,
                            y: center.y + sin(angle) * radius
                        )
                        let innerR = radius - (tick % 3 == 0 ? 14 : 8)
                        let inner = CGPoint(
                            x: center.x + cos(angle) * innerR,
                            y: center.y + sin(angle) * innerR
                        )
                        var tickPath = Path()
                        tickPath.move(to: inner)
                        tickPath.addLine(to: outer)
                        context.stroke(
                            tickPath,
                            with: .color(.white.opacity(tick % 3 == 0 ? 0.7 : 0.35)),
                            lineWidth: tick % 3 == 0 ? 2.4 : 1.2
                        )
                    }

                    // Hands (smooth sweep).
                    let hourAngle = ((hour + minute / 60) / 12) * 2 * .pi - .pi / 2
                    let minuteAngle = ((minute + second / 60) / 60) * 2 * .pi - .pi / 2
                    let secondAngle = (second / 60) * 2 * .pi - .pi / 2

                    func hand(angle: Double, length: CGFloat, width: CGFloat, color: Color) {
                        var path = Path()
                        path.move(to: center)
                        path.addLine(to: CGPoint(
                            x: center.x + cos(angle) * length,
                            y: center.y + sin(angle) * length
                        ))
                        context.stroke(path, with: .color(color), lineWidth: width)
                    }

                    hand(angle: hourAngle, length: radius * 0.52, width: 5, color: .white)
                    hand(angle: minuteAngle, length: radius * 0.76, width: 3.4, color: .white.opacity(0.9))
                    if showSeconds {
                        hand(angle: secondAngle, length: radius * 0.84, width: 1.4, color: .white.opacity(0.55))
                    }

                    let hub = Path(ellipseIn: CGRect(x: center.x - 4, y: center.y - 4, width: 8, height: 8))
                    context.fill(hub, with: .color(.white))
                }
                .frame(width: 190, height: 190)

                Text(DigitalClockView.timeString(for: date, showSeconds: showSeconds))
                    .font(.system(size: 26, weight: .light, design: .rounded))
                    .foregroundColor(.white.opacity(0.75))
            }
        }
    }
}
