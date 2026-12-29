import Foundation

struct VoiceCapabilities: Equatable, Sendable {
    var modelVersion: String
    var modelRelease: String?
    var referenceVersion: String
    var sdkVersion: String?
    var modelSha256: String?
    var pronunciationSupported: Bool
}

struct VoicePosition: Equatable, Sendable {
    var surah: Int
    var ayah: Int
    var word: Int
    var locked: Bool
    var timeMs: Double
    var segmentID: UUID
}

struct VoiceFlag: Equatable, Sendable, Identifiable {
    var id: String
    var surah: Int
    var ayah: Int
    var word: Int
    var state: String
    var errorClass: String
}

enum VoiceEngineError: Error, Equatable {
    case unavailable
    case permissionDenied
    case loadFailed(String)
    case interrupted
}

protocol RecitationEngine: AnyObject {
    var capabilities: VoiceCapabilities? { get }
    func prepare(progress: @escaping @Sendable (Double, String) -> Void) async throws
    func startMemorization(surah: Int, fromAyah: Int, toAyah: Int, segmentID: UUID) async throws
    func events() -> AsyncStream<EngineObservation>
    func stopAndDrain() async
    func dispose() async
}

enum EngineObservation: Equatable, Sendable {
    case position(VoicePosition)
    case flag(VoiceFlag)
    case failed(String)
}

/// Used only in previews and tests. Production code never constructs this type.
final class SimulatedRecitationEngine: RecitationEngine {
    var capabilities: VoiceCapabilities? = VoiceCapabilities(
        modelVersion: "simulated",
        modelRelease: nil,
        referenceVersion: "simulated",
        sdkVersion: nil,
        modelSha256: nil,
        pronunciationSupported: false
    )
    private var continuation: AsyncStream<EngineObservation>.Continuation?
    private var segmentID = UUID()

    func prepare(progress: @escaping @Sendable (Double, String) -> Void) async throws {
        progress(1, "simulated")
    }

    func startMemorization(surah: Int, fromAyah: Int, toAyah: Int, segmentID: UUID) async throws {
        self.segmentID = segmentID
    }

    func events() -> AsyncStream<EngineObservation> {
        AsyncStream { continuation in
            self.continuation = continuation
        }
    }

    func emit(_ observation: EngineObservation) {
        continuation?.yield(observation)
    }

    func stopAndDrain() async {
        continuation?.finish()
    }

    func dispose() async {
        continuation?.finish()
    }
}
