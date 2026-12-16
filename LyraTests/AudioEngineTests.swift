import XCTest
@testable import Lyra

final class AudioEngineTests: XCTestCase {

    func testFFTProduces48BandsInRange() {
        let fft = FFTAnalyzer(fftSize: 2048, bandCount: 48)
        // 440 Hz sine at 44.1 kHz.
        let samples: [Float] = (0 ..< 2048).map { i in
            Float(sin(2 * Double.pi * 440 * Double(i) / 44100)) * 0.8
        }
        let bands = fft.magnitudes(from: samples)
        XCTAssertEqual(bands.count, 48)
        for band in bands {
            XCTAssertGreaterThanOrEqual(band, 0)
            XCTAssertLessThanOrEqual(band, 1)
        }
        // The sine's energy should land somewhere audible, not everywhere.
        XCTAssertGreaterThan(bands.max() ?? 0, 0.3)
    }

    func testFFTShortInputGivesZeros() {
        let fft = FFTAnalyzer(fftSize: 2048, bandCount: 48)
        let bands = fft.magnitudes(from: [Float](repeating: 0.5, count: 100))
        XCTAssertEqual(bands.count, 48)
        XCTAssertTrue(bands.allSatisfy { $0 == 0 })
    }

    func testBeatDetectorPulsesOnOnset() {
        let detector = BeatDetector()
        let quiet = [Float](repeating: 0.05, count: 48)
        for _ in 0 ..< 30 { _ = detector.process(bands: quiet) }
        let loud = [Float](repeating: 0.9, count: 48)
        let pulse = detector.process(bands: loud)
        XCTAssertGreaterThan(pulse, 0.5)
        // Pulse decays when the signal stays flat.
        var last = pulse
        for _ in 0 ..< 10 { last = detector.process(bands: loud) }
        XCTAssertLessThan(last, pulse)
    }
}
