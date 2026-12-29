import AVFoundation
import AudioToolbox
import CoreAudio
import Foundation

struct Microphone: Identifiable {
    let id: String
    let name: String
    let device: AudioDeviceID

    static func inputs() -> [Microphone] {
        var property = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        let system = AudioObjectID(kAudioObjectSystemObject)
        var bytes: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &property, 0, nil, &bytes) == noErr else { return [] }
        var devices = [AudioDeviceID](repeating: 0, count: Int(bytes) / MemoryLayout<AudioDeviceID>.size)
        guard !devices.isEmpty, AudioObjectGetPropertyData(system, &property, 0, nil, &bytes, &devices) == noErr else { return [] }
        return devices.compactMap { device -> Microphone? in
            var streams = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreams,
                mScope: kAudioDevicePropertyScopeInput, mElement: kAudioObjectPropertyElementMain)
            var size: UInt32 = 0
            guard AudioObjectGetPropertyDataSize(device, &streams, 0, nil, &size) == noErr, size > 0 else { return nil }
            func read(_ key: AudioObjectPropertySelector) -> String? {
                var address = AudioObjectPropertyAddress(mSelector: key,
                    mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
                var result: Unmanaged<CFString>?
                var length = UInt32(MemoryLayout.size(ofValue: result))
                guard AudioObjectGetPropertyData(device, &address, 0, nil, &length, &result) == noErr,
                      let string = result?.takeRetainedValue() else { return nil }
                return string as String
            }
            guard let uid = read(kAudioDevicePropertyDeviceUID), let name = read(kAudioObjectPropertyName) else { return nil }
            return Microphone(id: uid, name: name, device: device)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

// The audio tap must never block on the ASR worker. It hands off owned PCM and
// serializes the last enqueue against stop(), so finish cannot overtake the tail.
private final class AudioGate {
    private let lock = NSLock()
    private var open = true
    private let deliver: (AVAudioPCMBuffer) -> Void
    init(_ deliver: @escaping (AVAudioPCMBuffer) -> Void) { self.deliver = deliver }

    func accept(_ buffer: AVAudioPCMBuffer) {
        guard buffer.frameLength > 0,
              let copy = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: buffer.frameLength) else { return }
        copy.frameLength = buffer.frameLength
        let source = UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList)
        let dest = UnsafeMutableAudioBufferListPointer(copy.mutableAudioBufferList)
        for i in source.indices {
            guard let src = source[i].mData, let dst = dest[i].mData,
                  source[i].mDataByteSize <= dest[i].mDataByteSize else { return }
            memcpy(dst, src, Int(source[i].mDataByteSize))
        }
        lock.lock()
        defer { lock.unlock() }
        if open { deliver(copy) }
    }
    func close() {
        lock.lock()
        open = false
        lock.unlock()
    }
}

private final class Resampler {
    private let converter: AVAudioConverter
    private let output: AVAudioFormat
    init(_ input: AVAudioFormat) throws {
        guard let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: input, to: format) else {
            throw DictationError("Cannot convert microphone audio to 16 kHz.")
        }
        self.converter = converter
        self.output = format
    }

    func samples(_ input: AVAudioPCMBuffer?) throws -> [Float] {
        var sent = false
        var pcm: [Float] = []
        guard let destination = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: 4096) else {
            throw DictationError("Could not allocate the audio buffer.")
        }
        while true {
            var error: NSError?
            destination.frameLength = 0
            let status = converter.convert(to: destination, error: &error) { _, status in
                guard let input else { status.pointee = .endOfStream; return nil }
                if sent { status.pointee = .noDataNow; return nil }
                sent = true
                status.pointee = .haveData
                return input
            }
            if let error { throw error }
            if status == .error { throw DictationError("Audio conversion failed.") }
            if let data = destination.floatChannelData, destination.frameLength > 0 {
                pcm.append(contentsOf: UnsafeBufferPointer(start: data[0], count: Int(destination.frameLength)))
            }
            if status != .haveData || destination.frameLength == 0 { return pcm }
        }
    }
}

final class DictationAudio {
    private let queue = DispatchQueue(label: "app.porgu.recognize", qos: .userInitiated)
    // Accessed exclusively on queue.
    private var models: LocalModels?
    private var converter: Resampler?
    private var utterance: Utterance?
    private var failure: Error?
    private var lastLevel: TimeInterval = 0
    // Accessed exclusively on the main thread.
    private var engine: AVAudioEngine?
    private var gate: AudioGate?

    func prepare(folder: URL, completion: @escaping (Error?) -> Void) {
        queue.async {
            do {
                self.models = try LocalModels(folder: folder)
                DispatchQueue.main.async { completion(nil) }
            } catch { DispatchQueue.main.async { completion(error) } }
        }
    }

    func start(language: Language, input: String, level: @escaping (Float) -> Void,
               failed: @escaping (Error) -> Void) throws {
        let engine = AVAudioEngine()
        let node = engine.inputNode
        if !input.isEmpty {
            guard let mic = Microphone.inputs().first(where: { $0.id == input }),
                  let unit = node.audioUnit else { throw DictationError("Select a connected microphone in Settings.") }
            var device = mic.device
            guard AudioUnitSetProperty(unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global,
                0, &device, UInt32(MemoryLayout.size(ofValue: device))) == noErr else {
                throw DictationError("Cannot open the selected microphone.")
            }
        }
        let format = node.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw DictationError("No microphone input.") }
        let resampler = try Resampler(format)
        queue.async {
            self.converter = resampler
            self.utterance = self.models.map { Utterance(models: $0, language: language) }
            self.failure = nil
            self.lastLevel = 0
        }
        let gate = AudioGate { [weak self] buffer in
            guard let self else { return }
            self.queue.async {
                guard let converter = self.converter, self.failure == nil else { return }
                do {
                    let pcm = try converter.samples(buffer)
                    let now = ProcessInfo.processInfo.systemUptime
                    if !pcm.isEmpty && now - self.lastLevel > 0.04 {
                        self.lastLevel = now
                        let rms = sqrt(pcm.reduce(Float(0)) { $0 + $1 * $1 } / Float(pcm.count))
                        let amplitude = min(1, sqrt(rms * 5))
                        DispatchQueue.main.async { level(amplitude) }
                    }
                    try self.utterance?.push(pcm)
                } catch {
                    self.failure = error
                    DispatchQueue.main.async { failed(error) }
                }
            }
        }
        node.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in gate.accept(buffer) }
        self.gate = gate
        self.engine = engine
        do { try engine.start() } catch { cancel(); throw error }
    }

    private func stopMicrophone() {
        gate?.close()
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
        gate = nil
    }

    func finish(tidy: Bool, completion: @escaping (Result<Transcript?, Error>) -> Void) {
        stopMicrophone()
        queue.async {
            let result = Result<Transcript?, Error> {
                if let failure = self.failure { throw failure }
                guard let utterance = self.utterance, let converter = self.converter else {
                    throw DictationError("Speech models are unavailable.")
                }
                try utterance.push(converter.samples(nil))
                return try utterance.finish(tidy: tidy)
            }
            self.reset()
            DispatchQueue.main.async { completion(result) }
        }
    }

    func cancel() {
        stopMicrophone()
        queue.async { self.reset() }
    }
    private func reset() {
        converter = nil
        utterance = nil
        failure = nil
    }
}
