import Accelerate
import AudioToolbox
import Combine
import CoreAudio
import Foundation

/// C render callback for the CoreAudio output-device tap.
/// Receives the audio that macOS is sending to the speakers and stores it
/// in the monitor's ring buffer.
private func lyraAudioTapCallback(
    inRefCon: UnsafeMutableRawPointer,
    ioActionFlags: UnsafeMutablePointer<AudioUnitRenderActionFlags>,
    inTimeStamp: UnsafePointer<AudioTimeStamp>,
    inBusNumber: UInt32,
    inNumberFrames: UInt32,
    ioData: UnsafeMutablePointer<AudioBufferList>?
) -> OSStatus {
    let monitor = Unmanaged<AudioLevelMonitor>.fromOpaque(inRefCon).takeUnretainedValue()
    guard let ioData = ioData else { return noErr }
    let bufferList = UnsafeMutableAudioBufferListPointer(ioData)
    // Non-interleaved stereo: buffer 0 is the left channel.
    if let first = bufferList.first, let data = first.mData {
        let samples = data.assumingMemoryBound(to: Float.self)
        let count = Int(inNumberFrames)
        monitor.appendSamples(samples, count: count)
    }
    return noErr
}

/// Captures the system audio (what you hear) through a public CoreAudio
/// output-device tap and turns it into spectrum bands + a beat pulse.
///
/// Requires the app to run non-sandboxed (this project ships without a
/// sandbox entitlement). No microphone access is used: only the audio that
/// macOS is already sending to the speakers is analysed, and nothing is
/// recorded or stored.
final class AudioLevelMonitor: ObservableObject {

    /// 48 normalised spectrum bands, low frequencies first. Updated ~30×/s.
    @Published var bands: [Float] = [Float](repeating: 0, count: 48)
    /// Overall loudness 0...1.
    @Published var rms: Float = 0
    /// Beat pulse 0...1, spikes on each beat and decays.
    @Published var beatPulse: Float = 0
    /// True while the audio tap is running.
    @Published var isActive = false

    private let fftSize = 2048
    private let bandCount = 48
    private lazy var fft = FFTAnalyzer(fftSize: fftSize, bandCount: bandCount)
    private let beatDetector = BeatDetector()

    private var audioUnit: AudioUnit?
    private var timer: DispatchSourceTimer?
    private let lock = NSLock()
    private var ring: [Float] = []

    /// Called by the C render callback (any thread). Appends mono samples.
    func appendSamples(_ samples: UnsafePointer<Float>, count: Int) {
        lock.lock()
        ring.append(contentsOf: UnsafeBufferPointer(start: samples, count: count))
        // Trim in batches (removeFirst is O(n)); analysis only needs the
        // newest fftSize samples.
        if ring.count > 32768 {
            ring.removeFirst(ring.count - 16384)
        }
        lock.unlock()
    }

    func start() {
        guard audioUnit == nil else { return }
        guard setupTap() else {
            isActive = false
            return
        }
        isActive = true

        // Analyse the newest samples ~30 times a second.
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now(), repeating: 1.0 / 30.0)
        timer.setEventHandler { [weak self] in self?.analyse() }
        timer.resume()
        self.timer = timer
    }

    func stop() {
        timer?.cancel()
        timer = nil
        if let unit = audioUnit {
            AudioOutputUnitStop(unit)
            AudioComponentInstanceDispose(unit)
            audioUnit = nil
        }
        isActive = false
    }

    deinit {
        stop()
    }

    // MARK: - CoreAudio tap setup

    private func setupTap() -> Bool {
        // Default output device.
        var deviceID = AudioDeviceID(0)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &deviceID
        ) == noErr else { return false }

        // Nominal sample rate of the device.
        var sampleRate: Float64 = 44100
        var rateAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyNominalSampleRate,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var rateSize = UInt32(MemoryLayout<Float64>.size)
        AudioObjectGetPropertyData(deviceID, &rateAddress, 0, nil, &rateSize, &sampleRate)

        // HAL output unit.
        var description = AudioComponentDescription(
            componentType: kAudioUnitType_Output,
            componentSubType: kAudioUnitSubType_HALOutput,
            componentManufacturer: kAudioUnitManufacturer_Apple,
            componentFlags: 0,
            componentFlagsMask: 0)
        guard let component = AudioComponentFindNext(nil, &description) else { return false }
        var unit: AudioUnit?
        guard AudioComponentInstanceNew(component, &unit) == noErr, let unit = unit else { return false }

        // Enable input on bus 1, disable output on bus 0 (we only listen).
        var enable: UInt32 = 1
        guard AudioUnitSetProperty(unit, kAudioOutputUnitProperty_EnableIO, kAudioUnitScope_Input, 1,
                                   &enable, UInt32(MemoryLayout<UInt32>.size)) == noErr else {
            AudioComponentInstanceDispose(unit)
            return false
        }
        var disable: UInt32 = 0
        AudioUnitSetProperty(unit, kAudioOutputUnitProperty_EnableIO, kAudioUnitScope_Output, 0,
                             &disable, UInt32(MemoryLayout<UInt32>.size))

        // Route the unit to the default output device.
        AudioUnitSetProperty(unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0,
                             &deviceID, UInt32(MemoryLayout<AudioDeviceID>.size))

        // Ask for Float32, non-interleaved stereo at the device sample rate.
        var format = AudioStreamBasicDescription(
            mSampleRate: sampleRate,
            mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsNonInterleaved,
            mBytesPerPacket: 4,
            mFramesPerPacket: 1,
            mBytesPerFrame: 4,
            mChannelsPerFrame: 2,
            mBitsPerChannel: 32,
            mReserved: 0)
        guard AudioUnitSetProperty(unit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, 1,
                                   &format, UInt32(MemoryLayout<AudioStreamBasicDescription>.size)) == noErr else {
            AudioComponentInstanceDispose(unit)
            return false
        }

        // Install the render callback.
        var callback = AURenderCallbackStruct(
            inputProc: lyraAudioTapCallback,
            inputProcRefCon: Unmanaged.passUnretained(self).toOpaque())
        guard AudioUnitSetProperty(unit, kAudioOutputUnitProperty_SetInputCallback, kAudioUnitScope_Global, 0,
                                   &callback, UInt32(MemoryLayout<AURenderCallbackStruct>.size)) == noErr else {
            AudioComponentInstanceDispose(unit)
            return false
        }

        guard AudioUnitInitialize(unit) == noErr,
              AudioOutputUnitStart(unit) == noErr else {
            AudioComponentInstanceDispose(unit)
            return false
        }

        audioUnit = unit
        return true
    }

    // MARK: - Analysis

    private func analyse() {
        lock.lock()
        let samples = Array(ring.suffix(fftSize))
        lock.unlock()
        guard samples.count >= fftSize else { return }

        // RMS loudness.
        var sum: Float = 0
        vDSP_svesq(samples, 1, &sum, vDSP_Length(samples.count))
        let meanSquare = sum / Float(samples.count)
        rms = min(1, sqrt(meanSquare) * 2.5)

        // Spectrum + beat.
        let newBands = fft.magnitudes(from: samples)
        // Smooth the bands so the visualizer moves gracefully.
        var smoothed = bands
        for i in 0 ..< min(newBands.count, smoothed.count) {
            smoothed[i] = max(newBands[i], smoothed[i] * 0.82)
        }
        bands = smoothed
        beatPulse = beatDetector.process(bands: newBands)
    }
}
