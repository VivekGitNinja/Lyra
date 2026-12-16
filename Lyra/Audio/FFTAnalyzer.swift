import Accelerate
import Foundation

/// Turns raw PCM samples into log-spaced spectrum bands (0...1).
///
/// Uses the Accelerate vDSP FFT. Input is mono Float32 audio; output is
/// `bandCount` bands, low frequencies first, each normalised to 0...1.
final class FFTAnalyzer {

    private let fftSize: Int
    private let bandCount: Int
    private let setup: FFTSetup
    private let log2n: vDSP_Length
    /// Hann window, computed once (it never changes for a given FFT size).
    private let window: [Float]

    init(fftSize: Int = 2048, bandCount: Int = 48) {
        self.fftSize = fftSize
        self.bandCount = bandCount
        self.log2n = vDSP_Length(log2(Double(fftSize)))
        self.setup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2))!
        var window = [Float](repeating: 0, count: fftSize)
        vDSP_hann_window(&window, vDSP_Length(fftSize), Int32(vDSP_HANN_NORM))
        self.window = window
    }

    deinit {
        vDSP_destroy_fftsetup(setup)
    }

    /// Returns `bandCount` normalised magnitudes for the given samples.
    /// If fewer than `fftSize` samples are supplied the result is all zeros.
    func magnitudes(from samples: [Float]) -> [Float] {
        guard samples.count >= fftSize else {
            return [Float](repeating: 0, count: bandCount)
        }

        // Window the frame (Hann) to reduce spectral leakage.
        var windowed = [Float](repeating: 0, count: fftSize)
        let frame = Array(samples.prefix(fftSize))
        vDSP_vmul(frame, 1, window, 1, &windowed, 1, vDSP_Length(fftSize))

        // Forward FFT (real input packed into a split-complex buffer).
        var real = [Float](repeating: 0, count: fftSize / 2)
        var imag = [Float](repeating: 0, count: fftSize / 2)
        var magnitudes = [Float](repeating: 0, count: fftSize / 2)
        real.withUnsafeMutableBufferPointer { realPtr in
            imag.withUnsafeMutableBufferPointer { imagPtr in
                var split = DSPSplitComplex(realp: realPtr.baseAddress!, imagp: imagPtr.baseAddress!)
                windowed.withUnsafeBufferPointer { inputPtr in
                    inputPtr.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: fftSize / 2) { complexPtr in
                        vDSP_ctoz(complexPtr, 2, &split, 1, vDSP_Length(fftSize / 2))
                    }
                }
                vDSP_fft_zrip(setup, &split, 1, log2n, FFTDirection(kFFTDirection_Forward))
                vDSP_zvmags(&split, 1, &magnitudes, 1, vDSP_Length(fftSize / 2))
            }
        }

        // Convert power to a 0...1 scale (log-ish) and group into log-spaced bands.
        var normalised = [Float](repeating: 0, count: fftSize / 2)
        var scale: Float = 1.0 / Float(fftSize)
        vDSP_vsmul(magnitudes, 1, &scale, &normalised, 1, vDSP_Length(fftSize / 2))
        var db = [Float](repeating: 0, count: fftSize / 2)
        var floor: Float = 1e-6
        vDSP_vdbcon(normalised, 1, &floor, &db, 1, vDSP_Length(fftSize / 2), 0)
        // dB range roughly -80...0 -> map to 0...1.
        var mapped = [Float](repeating: 0, count: fftSize / 2)
        for i in 0 ..< db.count {
            mapped[i] = min(1, max(0, (db[i] + 80) / 80))
        }

        // Log-spaced bands: each band covers a growing slice of the spectrum.
        var bands = [Float](repeating: 0, count: bandCount)
        let usable = fftSize / 2
        for b in 0 ..< bandCount {
            let t0 = pow(Double(b) / Double(bandCount), 1.6)
            let t1 = pow(Double(b + 1) / Double(bandCount), 1.6)
            let start = Int(t0 * Double(usable))
            let end = max(start + 1, Int(t1 * Double(usable)))
            var sum: Float = 0
            for i in start ..< min(end, usable) { sum += mapped[i] }
            bands[b] = sum / Float(max(1, min(end, usable) - start))
        }
        return bands
    }
}
