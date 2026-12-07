import Foundation

/// Simple beat/onset detector based on spectral flux.
///
/// Keeps a running average of the spectrum energy; when the current energy
/// jumps well above the average it emits a pulse (1.0) that decays back to 0.
final class BeatDetector {

    private var previousBands: [Float] = []
    private var averageFlux: Float = 0.01
    private(set) var pulse: Float = 0

    /// Feed one frame of spectrum bands; returns the current beat pulse 0...1.
    func process(bands: [Float]) -> Float {
        guard !bands.isEmpty else { return pulse }

        // Spectral flux: sum of positive changes since the previous frame.
        var flux: Float = 0
        if !previousBands.isEmpty {
            for i in 0 ..< min(bands.count, previousBands.count) {
                let diff = bands[i] - previousBands[i]
                if diff > 0 { flux += diff }
            }
        }
        previousBands = bands

        // Adaptive threshold: flux must beat the running average.
        averageFlux = averageFlux * 0.92 + flux * 0.08
        let threshold = averageFlux * 1.6 + 0.02
        if flux > threshold {
            pulse = 1.0
        }

        // Decay the pulse.
        pulse *= 0.86
        if pulse < 0.01 { pulse = 0 }
        return pulse
    }

    func reset() {
        previousBands = []
        averageFlux = 0.01
        pulse = 0
    }
}
