import Foundation
import SwiftUI

@MainActor
final class SessionController: ObservableObject {
    @Published var phase: SessionPhase = .idle
    @Published var range = PassageRange(surah: 67, startAyah: 1, endAyah: 10)
    @Published var mode: PracticeMode = .nextAyah
    @Published var sourceAyah = 1
    @Published var hint: HintLevel = .covered
    @Published var listening = false
    @Published var showCloseChoices = false
    @Published var results: SessionResults?
    @Published var errorMessage: String?
    @Published var downloadProgress: Double = 0
    @Published var highlightedWord: Int?
    @Published var voiceFlags: [VoiceFlag] = []
    @Published var needsSelfAssessment = false
    @Published var emphasizeHint = false

    let edition: EditionBundle
    private let progress: ProgressRepository
    private let clock: Clock
    private var sessionRecord: PracticeSessionRecord?
    private var boundaryStates: [BoundaryAttemptState] = []
    private var currentIndex = 0
    private var engine: TilawaAdapter?
    private var eventTask: Task<Void, Never>?
    private var segmentID = UUID()
    private var hintTask: Task<Void, Never>?
    private var practiced = 0
    private var independent = 0
    private var assisted = 0

    init(edition: EditionBundle, progress: ProgressRepository, clock: Clock) {
        self.edition = edition
        self.progress = progress
        self.clock = clock
    }

    var source: AyahRecord? { ayah(sourceAyah) }
    var destination: AyahRecord? { ayah(sourceAyah + 1) }

    var currentBoundary: BoundaryID? {
        guard sourceAyah + 1 <= range.endAyah else { return nil }
        return BoundaryID(
            editionID: edition.edition.id,
            editionVersion: edition.edition.version,
            surah: range.surah,
            fromAyah: sourceAyah,
            toAyah: sourceAyah + 1
        )
    }

    func ayah(_ number: Int) -> AyahRecord? {
        edition.ayahs.first { $0.surah == range.surah && $0.ayah == number }
    }

    func start(range: PassageRange, mode: PracticeMode, voice: Bool) {
        self.range = range
        self.mode = mode
        sourceAyah = range.startAyah
        hint = mode == .follow ? .fullAyah : .covered
        practiced = 0
        independent = 0
        assisted = 0
        results = nil
        errorMessage = nil
        boundaryStates = range.boundaries.map { pair in
            BoundaryAttemptState(
                boundary: BoundaryID(
                    editionID: edition.edition.id,
                    editionVersion: edition.edition.version,
                    surah: range.surah,
                    fromAyah: pair.0,
                    toAyah: pair.1
                )
            )
        }
        currentIndex = 0
        let record = PracticeSessionRecord(editionID: edition.edition.id, range: range, mode: mode, startedAt: clock.now())
        sessionRecord = record
        try? progress.recordSession(record)
        if voice && edition.edition.capabilities.voiceTracking && edition.edition.riwayah == "hafs" {
            phase = .preparing
            Task { await beginVoice() }
        } else {
            phase = .manualPractice
            scheduleHintEmphasis()
        }
    }

    func tapHint() {
        guard let destination else { return }
        let page = destination.page.map { String(localized: "Page \($0)") }
        hint = HintLadder.nextLevel(after: hint, ayah: destination, pageLabel: page)
        if currentIndex < boundaryStates.count {
            TransitionReducer.applyHint(&boundaryStates[currentIndex], level: hint)
        }
        emphasizeHint = false
        scheduleHintEmphasis()
    }

    func reveal() {
        hint = .fullAyah
        if currentIndex < boundaryStates.count {
            TransitionReducer.applyHint(&boundaryStates[currentIndex], level: .fullAyah)
        }
    }

    func savePlace() {
        guard let boundary = currentBoundary else { return }
        if currentIndex < boundaryStates.count {
            boundaryStates[currentIndex].saved = true
            TransitionReducer.applyHint(&boundaryStates[currentIndex], level: max(hint, .locationCue))
        }
        record(outcome: .assisted, hint: hint, source: .manual, boundary: boundary)
    }

    func remembered() {
        finishBoundary(outcome: hint > .covered ? .assisted : .independent)
    }

    func practiceAgain() {
        finishBoundary(outcome: .practiceAgain)
    }

    func pause() {
        listening = false
        phase = .interrupted
        Task { await engine?.stopAndDrain() }
    }

    func resumeAfterInterruption() {
        phase = .preparing
        Task { await beginVoice() }
    }

    func continueFromClose() {
        showCloseChoices = false
    }

    func saveAndExit() {
        showCloseChoices = false
        finalize(status: .finished)
    }

    func discardAttempt() {
        showCloseChoices = false
        if let sessionRecord {
            try? progress.finishSession(sessionRecord, status: .discarded)
        }
        phase = .idle
        results = nil
    }

    func finish() {
        finalize(status: .finished)
    }

    private func finishBoundary(outcome: AttemptOutcome) {
        guard let boundary = currentBoundary else {
            finalize(status: .finished)
            return
        }
        record(outcome: outcome, hint: hint, source: listening ? .voice : .manual, boundary: boundary)
        advance()
    }

    private func record(outcome: AttemptOutcome, hint: HintLevel, source: EvidenceSource, boundary: BoundaryID) {
        let day = LocalDay.from(clock.now(), calendar: clock.calendar)
        let attempt = AttemptRecord(
            id: UUID(),
            sessionID: sessionRecord?.id ?? UUID(),
            boundaryKey: boundary.key,
            time: clock.now(),
            localDay: day.value,
            outcome: outcome,
            hintLevel: hint.rawValue,
            evidenceSource: source,
            ignored: false
        )
        try? progress.saveAttempt(attempt)
        practiced += 1
        if outcome == .independent { independent += 1 }
        if outcome == .assisted || outcome == .practiceAgain { assisted += 1 }
    }

    private func advance() {
        hint = mode == .follow ? .fullAyah : .covered
        highlightedWord = nil
        needsSelfAssessment = false
        if sourceAyah + 1 < range.endAyah {
            sourceAyah += 1
            currentIndex += 1
            scheduleHintEmphasis()
        } else {
            finalize(status: .finished)
        }
    }

    private func finalize(status: SessionStatus) {
        hintTask?.cancel()
        listening = false
        Task { await engine?.stopAndDrain() }
        if let sessionRecord {
            try? progress.finishSession(sessionRecord, status: status)
        }
        results = SessionResults(
            practiced: practiced,
            independent: independent,
            revisit: assisted,
            manual: true
        )
        phase = .results
    }

    private func beginVoice() async {
        do {
            let granted = await MicrophonePermission.request()
            guard granted else {
                errorMessage = String(localized: "Microphone access was declined. You can continue with manual practice.")
                phase = .manualPractice
                return
            }
            let adapter = engine ?? TilawaAdapter()
            engine = adapter
            try await adapter.prepare { [weak self] fraction, _ in
                Task { @MainActor in self?.downloadProgress = fraction }
            }
            segmentID = UUID()
            try await adapter.startMemorization(
                surah: range.surah,
                fromAyah: range.startAyah,
                toAyah: range.endAyah,
                segmentID: segmentID
            )
            listening = true
            phase = .listening
            eventTask?.cancel()
            eventTask = Task { [weak self] in
                guard let self else { return }
                for await observation in adapter.events() {
                    await MainActor.run { self.handle(observation) }
                }
            }
        } catch {
            errorMessage = String(localized: "Voice following could not start. Manual practice is still available.")
            phase = .manualPractice
        }
    }

    private func handle(_ observation: EngineObservation) {
        switch observation {
        case .position(let position):
            guard position.segmentID == segmentID else { return }
            highlightedWord = position.locked ? position.word : highlightedWord
            guard currentIndex < boundaryStates.count else { return }
            if let source, position.ayah == source.ayah {
                TransitionReducer.armIfSourceEnded(
                    &boundaryStates[currentIndex],
                    observedAyah: position.ayah,
                    observedWord: position.word,
                    sourceWordCount: source.sdkWordCount
                )
            }
            if let destination {
                TransitionReducer.observeDestination(
                    &boundaryStates[currentIndex],
                    observedAyah: position.ayah,
                    observedWord: position.word,
                    destinationWordCount: destination.sdkWordCount,
                    locked: position.locked
                )
                if mode == .fromMemory && position.locked && position.ayah == destination.ayah && !boundaryStates[currentIndex].jumped {
                    hint = max(hint, HintLevel(rawValue: min(position.word, 4)) ?? hint)
                }
                if boundaryStates[currentIndex].destinationMatches >= min(2, destination.sdkWordCount) && boundaryStates[currentIndex].armed {
                    let outcome = TransitionReducer.classify(boundaryStates[currentIndex], sessionEndedEarly: false)
                    if outcome == .independent || outcome == .assisted {
                        finishBoundary(outcome: outcome)
                    } else {
                        needsSelfAssessment = true
                    }
                }
            }
        case .flag(let flag):
            if flag.state == "confirmed" {
                if !voiceFlags.contains(where: { $0.id == flag.id }) {
                    voiceFlags.append(flag)
                }
            } else if flag.state == "resolved" || flag.state == "uncertain" {
                voiceFlags.removeAll { $0.id == flag.id }
            }
        case .failed(let message):
            errorMessage = message
            phase = .recoverableError
            listening = false
        }
    }

    private func scheduleHintEmphasis() {
        hintTask?.cancel()
        emphasizeHint = false
        let delay = progress.preferences().pauseDelay
        hintTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard let self, self.phase == .manualPractice || self.phase == .listening else { return }
                self.emphasizeHint = true
            }
        }
    }
}

struct SessionResults: Equatable {
    var practiced: Int
    var independent: Int
    var revisit: Int
    var manual: Bool
}
