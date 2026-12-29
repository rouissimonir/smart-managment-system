import XCTest
@testable import Wasl

final class TransitionReducerTests: XCTestCase {
    func testIndependentContinuationRequiresSourceEndingThenTwoDestinationWords() {
        var state = makeState()
        TransitionReducer.armIfSourceEnded(&state, observedAyah: 4, observedWord: 10, sourceWordCount: 10)
        XCTAssertTrue(state.armed)
        TransitionReducer.observeDestination(&state, observedAyah: 5, observedWord: 1, destinationWordCount: 12, locked: true)
        XCTAssertTrue(state.pending)
        TransitionReducer.observeDestination(&state, observedAyah: 5, observedWord: 2, destinationWordCount: 12, locked: true)
        XCTAssertEqual(TransitionReducer.classify(state, sessionEndedEarly: false), .independent)
    }

    func testDuplicatePositionIsIgnored() {
        var state = makeState()
        TransitionReducer.armIfSourceEnded(&state, observedAyah: 4, observedWord: 10, sourceWordCount: 10)
        TransitionReducer.observeDestination(&state, observedAyah: 5, observedWord: 1, destinationWordCount: 12, locked: true)
        TransitionReducer.observeDestination(&state, observedAyah: 5, observedWord: 1, destinationWordCount: 12, locked: true)
        XCTAssertEqual(state.destinationMatches, 1)
    }

    func testStartingInDestinationDoesNotProveRecall() {
        var state = makeState()
        TransitionReducer.observeDestination(&state, observedAyah: 5, observedWord: 2, destinationWordCount: 12, locked: true)
        XCTAssertTrue(state.startedInDestination)
        XCTAssertEqual(TransitionReducer.classify(state, sessionEndedEarly: false), .unscored)
    }

    func testHelpMakesAttemptAssisted() {
        var state = makeState()
        TransitionReducer.applyHint(&state, level: .firstWord)
        TransitionReducer.armIfSourceEnded(&state, observedAyah: 4, observedWord: 10, sourceWordCount: 10)
        TransitionReducer.observeDestination(&state, observedAyah: 5, observedWord: 2, destinationWordCount: 12, locked: true)
        XCTAssertEqual(TransitionReducer.classify(state, sessionEndedEarly: false), .assisted)
    }

    func testUncertainTrackingStaysUnscored() {
        var state = makeState()
        TransitionReducer.armIfSourceEnded(&state, observedAyah: 4, observedWord: 10, sourceWordCount: 10)
        TransitionReducer.observeDestination(&state, observedAyah: 5, observedWord: 2, destinationWordCount: 12, locked: false)
        XCTAssertEqual(TransitionReducer.classify(state, sessionEndedEarly: false), .unscored)
    }

    func testOneWordAyahNeedsTheFullWord() {
        var state = makeState()
        TransitionReducer.armIfSourceEnded(&state, observedAyah: 4, observedWord: 10, sourceWordCount: 10)
        TransitionReducer.observeDestination(&state, observedAyah: 5, observedWord: 1, destinationWordCount: 1, locked: true)
        XCTAssertFalse(state.pending)
        XCTAssertEqual(state.destinationMatches, 1)
    }

    func testSilenceDoesNotCreateFailure() {
        let state = makeState()
        XCTAssertNil(state.outcome)
        XCTAssertEqual(TransitionReducer.classify(state, sessionEndedEarly: false), .unscored)
    }

    func testHintLadderSkipsEmptyLevelsAndTreatsOneWordAsFullReveal() {
        let ayah = AyahRecord(
            surah: 42,
            ayah: 2,
            text: "عٓسٓقٓ",
            sha256: "",
            searchKey: "",
            page: 483,
            basmalaPrefix: false,
            tokens: [TokenRecord(text: "عٓسٓقٓ", kind: "word", utf16Start: 0, utf16Length: 5, sdkWord: 1)],
            sdkWordCount: 1
        )
        let first = HintLadder.presentation(for: ayah, requested: .firstWord, pageLabel: "Page 483")
        XCTAssertTrue(first.countsAsFullReveal)
        XCTAssertEqual(first.level, .fullAyah)
    }

    private func makeState() -> BoundaryAttemptState {
        BoundaryAttemptState(
            boundary: BoundaryID(
                editionID: "hafs-tanzil-uthmani-1.1",
                editionVersion: "1.1",
                surah: 67,
                fromAyah: 4,
                toAyah: 5
            )
        )
    }
}
