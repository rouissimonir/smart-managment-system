import AVFoundation
import Foundation

/// One microphone owner. Does not keep raw audio after the buffer is handed to the engine.
final class AudioCoordinator: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private let queue = DispatchQueue(label: "app.wasl.audio")
    private var running = false

    func start(handler: @escaping (AVAudioPCMBuffer) -> Void) throws {
        try queue.sync {
            guard !running else { return }
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker])
            try session.setActive(true)
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                throw VoiceEngineError.loadFailed("No audio input")
            }
            input.installTap(onBus: 0, bufferSize: 4096, format: format) { buffer, _ in
                handler(buffer)
            }
            engine.prepare()
            try engine.start()
            running = true
        }
    }

    func stop() {
        queue.sync {
            guard running else { return }
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            running = false
        }
    }
}

enum MicrophonePermission {
    static func request() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    static var status: AVAudioSession.RecordPermission {
        AVAudioSession.sharedInstance().recordPermission
    }
}
