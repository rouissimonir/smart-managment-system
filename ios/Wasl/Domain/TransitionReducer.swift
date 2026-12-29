import Foundation

enum SessionEvent: Equatable, Sendable {
    case began
    case hintTapped
    case revealTapped
    case savePlace
    case pause
    case resume
    case closeRequested
    case continuePractice
    case discardAttempt
    case finish
    case selfAssessRemembered
    case selfAssessPracticeAgain
    case markedPausing
    case markedTrackingWrong
    case voicePosition(surah: Int, ayah: Int, word: Int, locked: Bool, timeMs: Double)
    case voiceUncertain
    case interrupted
    case silence
    case duplicatePosition
}

struct BoundaryAttemptState: Equatable, Sendable {
    var boundary: BoundaryID
    var armed: Bool = false
    var destinationMatches: Int = 0
    var lastObservedWord: Int?
    var highestHint: HintLevel = .covered
    var helpRequested: Bool = false
    var saved: Bool = false
    var pending: Bool = false
    var outcome: AttemptOutcome?
    var jumped: Bool = false
    var startedInDestination: Bool = false
}

struct SessionSnapshot: Equatable, Sendable {
    var phase: SessionPhase
    var range: PassageRange
    var mode: PracticeMode
    var currentSourceAyah: Int
    var hint: HintLevel
    var listening: Bool
    var boundaries: [BoundaryAttemptState]
    var interruptionPreservedAyah: Int?
}

enum SessionPhase: String, Equatable, Sendable {
    case idle
    case preparing
    case ready
    case listening
    case manualPractice
    case interrupted
    case finalizing
    case results
    case recoverableError
}

enum TransitionReducer {
    static func armIfSourceEnded(_ state: inout BoundaryAttemptState, observedAyah: Int, observedWord: Int, sourceWordCount: Int) {
        guard observedAyah == state.boundary.fromAyah, observedWord >= sourceWordCount else { return }
        state.armed = true
    }

    static func observeDestination(
        _ state: inout BoundaryAttemptState,
        observedAyah: Int,
        observedWord: Int,
        destinationWordCount: Int,
        locked: Bool
    ) {
        guard locked else {
            state.pending = true
            return
        }
        if observedAyah == state.boundary.toAyah && !state.armed {
            state.startedInDestination = true
            state.pending = true
            return
        }
        guard state.armed, observedAyah == state.boundary.toAyah else { return }
        if let last = state.lastObservedWord, observedWord == last {
            return
        }
        if let last = state.lastObservedWord, observedWord < last {
            state.destinationMatches = 0
        }
        state.lastObservedWord = observedWord
        let needed = destinationWordCount == 1 ? 1 : 2
        if observedWord >= needed {
            state.destinationMatches = needed
            state.pending = false
        } else {
            state.destinationMatches = observedWord
            state.pending = true
        }
    }

    static func classify(_ state: BoundaryAttemptState, sessionEndedEarly: Bool) -> AttemptOutcome {
        if state.helpRequested || state.highestHint > .covered {
            return .assisted
        }
        if state.startedInDestination || state.jumped || sessionEndedEarly || state.pending {
            return .unscored
        }
        if state.destinationMatches >= (state.destinationMatches == 1 && state.lastObservedWord == 1 ? 1 : 2) && state.armed {
            return .independent
        }
        return .unscored
    }

    static func applyHint(_ state: inout BoundaryAttemptState, level: HintLevel) {
        state.helpRequested = true
        if level > state.highestHint {
            state.highestHint = level
        }
    }
}
