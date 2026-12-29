import AVFoundation
import Foundation

#if canImport(Tilawa)
import Tilawa
#endif

/// Serial owner of the Tilawa engine. Telemetry stays off. Pronunciation checks stay off.
/// Custom capture is used because the SDK microphone helper restarts itself after interruptions.
actor TilawaAdapter: RecitationEngine {
    nonisolated(unsafe) private(set) var capabilities: VoiceCapabilities?
    private var continuation: AsyncStream<EngineObservation>.Continuation?
    private var currentSegment = UUID()
    private var capture: AudioCoordinator?
    #if canImport(Tilawa)
    private var engine: Tilawa?
    private var session: TilawaSession?
    #endif
    private var eventTask: Task<Void, Never>?
    private var finalized = false

    func prepare(progress: @escaping @Sendable (Double, String) -> Void) async throws {
        #if canImport(Tilawa)
        if engine != nil { return }
        var options = TilawaOptions(telemetry: false) { update in
            progress(update.fraction, update.stage)
        }
        options.telemetry = false
        let created = try await Tilawa.create(options)
        engine = created
        let caps = created.capabilities
        capabilities = VoiceCapabilities(
            modelVersion: caps.modelVersion,
            modelRelease: caps.modelRelease,
            referenceVersion: caps.referenceVersion,
            sdkVersion: caps.sdkVersion,
            modelSha256: caps.modelSha256,
            pronunciationSupported: false
        )
        #else
        throw VoiceEngineError.unavailable
        #endif
    }

    func startMemorization(surah: Int, fromAyah: Int, toAyah: Int, segmentID: UUID) async throws {
        #if canImport(Tilawa)
        guard let engine else { throw VoiceEngineError.loadFailed("Engine is not prepared") }
        await stopAndDrain()
        finalized = false
        currentSegment = segmentID
        let passage = Passage(surah: surah, fromAyah: fromAyah, toAyah: toAyah)
        let policy = SessionPolicy(pronunciation: nil)
        let session = try await engine.startMemorization(passage, policy: policy)
        self.session = session
        let coordinator = AudioCoordinator()
        capture = coordinator
        try coordinator.start { [weak session] buffer in
            session?.pushAudio(buffer)
        }
        eventTask = Task { [weak self] in
            do {
                for try await event in session.events {
                    await self?.handle(event, segmentID: segmentID)
                }
            } catch {
                return
            }
        }
        #else
        throw VoiceEngineError.unavailable
        #endif
    }

    nonisolated func events() -> AsyncStream<EngineObservation> {
        AsyncStream { continuation in
            Task { await self.setContinuation(continuation) }
        }
    }

    private func setContinuation(_ continuation: AsyncStream<EngineObservation>.Continuation) {
        self.continuation = continuation
    }

    func stopAndDrain() async {
        capture?.stop()
        capture = nil
        #if canImport(Tilawa)
        if !finalized, let session {
            finalized = true
            _ = try? await session.end()
        }
        session = nil
        #endif
        eventTask?.cancel()
        eventTask = nil
    }

    func dispose() async {
        await stopAndDrain()
        #if canImport(Tilawa)
        await engine?.dispose()
        engine = nil
        #endif
        continuation?.finish()
    }

    #if canImport(Tilawa)
    private func handle(_ event: TilawaEvent, segmentID: UUID) {
        guard segmentID == currentSegment else { return }
        switch event {
        case .position(let position):
            guard let word = position.observed.first?.word else { return }
            let locked = position.state == .locked
            continuation?.yield(.position(VoicePosition(
                surah: word.surah,
                ayah: word.ayah,
                word: word.word,
                locked: locked,
                timeMs: position.timeMs,
                segmentID: segmentID
            )))
        case .checker(let checker):
            continuation?.yield(.flag(VoiceFlag(
                id: checker.id,
                surah: checker.location.surah,
                ayah: checker.location.ayah,
                word: checker.location.word,
                state: checker.state.rawValue,
                errorClass: checker.errorClass.rawValue
            )))
        default:
            break
        }
    }
    #endif
}
