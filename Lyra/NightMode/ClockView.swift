import SwiftUI

/// The big clock at the top of the night-mode window:
/// date above ("Fri 13 Nov"), large time below ("00:46").
/// The time crossfades gently each time the minute changes.
struct ClockView: View {

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE d MMM"
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let date = timeline.date
            VStack(spacing: 2) {
                Text(Self.dateFormatter.string(from: date))
                    .font(.system(size: 20, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.65))
                    .tracking(2)
                Text(Self.timeFormatter.string(from: date))
                    .font(.system(size: 110, weight: .thin, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    // New identity each minute → crossfade on change.
                    .id(Self.timeFormatter.string(from: date))
                    .transition(.opacity)
                    .animation(.easeInOut(duration: 0.6), value: Self.timeFormatter.string(from: date))
            }
        }
    }
}
