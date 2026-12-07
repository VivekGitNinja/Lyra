import SwiftUI

/// The big clock at the top of the night-mode window:
/// date above ("Fri 13 Nov"), large time below ("00:46").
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
            VStack(spacing: 2) {
                Text(Self.dateFormatter.string(from: timeline.date))
                    .font(.system(size: 20, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.65))
                    .tracking(2)
                Text(Self.timeFormatter.string(from: timeline.date))
                    .font(.system(size: 110, weight: .thin, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
        }
    }
}
