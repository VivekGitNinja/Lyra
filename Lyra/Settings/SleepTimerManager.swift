import Combine
import Foundation

/// Sleep timer: counts down from the chosen length; when it fires, the
/// night-mode window fades out and (optionally) the music pauses.
final class SleepTimerManager: ObservableObject {

    /// Seconds left, or nil when no timer is running.
    @Published private(set) var remainingSeconds: Int?

    /// Called on the main queue when the timer fires.
    var onFire: (() -> Void)?

    private var timer: DispatchSourceTimer?
    private var endDate: Date?

    var isRunning: Bool { remainingSeconds != nil }

    /// Human-readable remaining time ("24:59"), or nil when off.
    var remainingText: String? {
        guard let remaining = remainingSeconds else { return nil }
        return "\(remaining / 60):\(String(format: "%02d", remaining % 60))"
    }

    func start(minutes: Int) {
        cancel()
        guard minutes > 0 else { return }
        endDate = Date().addingTimeInterval(Double(minutes) * 60)
        remainingSeconds = minutes * 60
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + 1, repeating: 1.0)
        timer.setEventHandler { [weak self] in self?.tick() }
        timer.resume()
        self.timer = timer
    }

    func cancel() {
        timer?.cancel()
        timer = nil
        endDate = nil
        remainingSeconds = nil
    }

    private func tick() {
        guard let endDate = endDate else { return }
        let remaining = Int(endDate.timeIntervalSinceNow.rounded())
        if remaining <= 0 {
            cancel()
            onFire?()
        } else {
            remainingSeconds = remaining
        }
    }
}
