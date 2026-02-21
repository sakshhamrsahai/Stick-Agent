import AVFoundation

@Observable
final class AudioRecorder {
    var isRecording = false

    private var audioEngine: AVAudioEngine?
    private var audioFile: AVAudioFile?
    private var fileURL: URL?
    private var silenceTimer: Timer?
    private let silenceThreshold: Float = 0.01
    private let silenceDuration: TimeInterval = 1.5

    func startRecording() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        try session.setActive(true)

        let engine = AVAudioEngine()
        let inputNode = engine.inputNode
        var format = inputNode.outputFormat(forBus: 0)

        // Simulator can report 0 Hz — fall back to 16kHz mono (ideal for speech)
        if format.sampleRate == 0 || format.channelCount == 0 {
            guard let fallback = AVAudioFormat(standardFormatWithSampleRate: 16000, channels: 1) else {
                throw AudioRecorderError.invalidFormat
            }
            format = fallback
        }

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).wav")
        let audioFile = try AVAudioFile(forWriting: url, settings: format.settings)

        self.audioEngine = engine
        self.audioFile = audioFile
        self.fileURL = url

        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let self else { return }
            try? audioFile.write(from: buffer)
            let rms = self.rms(buffer: buffer)
            Task { @MainActor in
                self.handleAudioLevel(rms)
            }
        }

        engine.prepare()
        try engine.start()
        isRecording = true
        resetSilenceTimer()
    }

    func stopRecording() -> Data? {
        silenceTimer?.invalidate()
        silenceTimer = nil
        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine?.stop()
        audioEngine = nil
        audioFile = nil
        isRecording = false

        guard let url = fileURL else { return nil }
        defer { try? FileManager.default.removeItem(at: url) }
        return try? Data(contentsOf: url)
    }

    private func handleAudioLevel(_ level: Float) {
        if level > silenceThreshold {
            resetSilenceTimer()
        }
    }

    private func resetSilenceTimer() {
        silenceTimer?.invalidate()
        silenceTimer = Timer.scheduledTimer(withTimeInterval: silenceDuration, repeats: false) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                guard self.isRecording else { return }
                NotificationCenter.default.post(name: .silenceDetected, object: nil)
            }
        }
    }

    private nonisolated func rms(buffer: AVAudioPCMBuffer) -> Float {
        guard let channelData = buffer.floatChannelData else { return 0 }
        let frames = Int(buffer.frameLength)
        var sum: Float = 0
        for i in 0..<frames {
            let sample = channelData[0][i]
            sum += sample * sample
        }
        return sqrt(sum / Float(max(frames, 1)))
    }
}

enum AudioRecorderError: Error {
    case invalidFormat
}

extension Notification.Name {
    static let silenceDetected = Notification.Name("silenceDetected")
}
