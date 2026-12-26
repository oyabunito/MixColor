import AVFoundation
import MurmureCore

/// Convertit n'importe quel format audio vers celui de Whisper (mono, 16 kHz).
final class WhisperAudioConverter {
    static let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000,
                                      channels: 1, interleaved: false)!
    private let converter: AVAudioConverter

    init?(from input: AVAudioFormat) {
        guard let converter = AVAudioConverter(from: input, to: Self.format) else { return nil }
        self.converter = converter
    }

    static func samples(ofFile path: String) throws -> [Float] {
        let file = try AVAudioFile(forReading: URL(fileURLWithPath: path))
        guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                            frameCapacity: AVAudioFrameCount(file.length)),
              let converter = WhisperAudioConverter(from: file.processingFormat) else {
            throw MurmureError("Fichier audio illisible.")
        }
        try file.read(into: buffer)
        return converter.convert(buffer)
    }

    func convert(_ buffer: AVAudioPCMBuffer) -> [Float] {
        let ratio = Self.format.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 1024
        guard let output = AVAudioPCMBuffer(pcmFormat: Self.format, frameCapacity: capacity) else { return [] }
        var consumed = false
        converter.convert(to: output, error: nil) { _, status in
            if consumed {
                status.pointee = .noDataNow
                return nil
            }
            consumed = true
            status.pointee = .haveData
            return buffer
        }
        guard let data = output.floatChannelData?[0] else { return [] }
        return Array(UnsafeBufferPointer(start: data, count: Int(output.frameLength)))
    }
}

/// Enregistre le micro en mémoire uniquement : rien n'est écrit sur le disque.
final class Recorder {
    /// Niveau sonore, appelé sur un fil audio.
    var onLevel: ((Float) -> Void)?

    /// Tests automatiques : remplace le micro par un fichier (MURMURE_TEST_AUDIO).
    private let testSamples = ProcessInfo.processInfo.environment["MURMURE_TEST_AUDIO"].flatMap {
        try? WhisperAudioConverter.samples(ofFile: $0)
    }
    var isSimulated: Bool { testSamples != nil }

    private var engine: AVAudioEngine?
    private var observer: NSObjectProtocol?
    private let lock = NSLock()
    private var samples: [Float] = []

    func start() throws {
        teardown()
        lock.withLock { samples = [] }
        if testSamples != nil { return }
        try startEngine()
    }

    func stop() -> [Float] {
        teardown()
        if let testSamples { return testSamples }
        return lock.withLock {
            defer { samples = [] }
            return samples
        }
    }

    private func startEngine() throws {
        // Un moteur neuf à chaque fois : suit le micro choisi dans les réglages du Mac.
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0,
              let converter = WhisperAudioConverter(from: format) else {
            throw MurmureError("Aucun micro disponible.")
        }
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let self else { return }
            let chunk = converter.convert(buffer)
            self.lock.withLock { self.samples += chunk }
            self.onLevel?(AudioGate.rms(chunk[...]))
        }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            throw error
        }
        self.engine = engine
        // Micro branché ou débranché en cours de dictée (AirPods…) : on repart sans perdre le début.
        observer = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            guard let self, self.engine != nil else { return }
            self.teardown()
            try? self.startEngine()
        }
    }

    private func teardown() {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
    }
}
