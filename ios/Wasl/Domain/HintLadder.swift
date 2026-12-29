import Foundation

struct HintPresentation: Equatable, Sendable {
    var level: HintLevel
    var revealedSDKWords: Int
    var locationCue: String?
    var revealedText: String
    var countsAsFullReveal: Bool
}

enum HintLadder {
    /// Builds the next useful hint. Levels that add no information are skipped.
    static func presentation(
        for ayah: AyahRecord,
        requested: HintLevel,
        pageLabel: String?
    ) -> HintPresentation {
        let words = ayah.sdkWords
        if words.isEmpty {
            return HintPresentation(level: .fullAyah, revealedSDKWords: 0, locationCue: nil, revealedText: ayah.text, countsAsFullReveal: true)
        }

        var level = requested
        if words.count == 1 && level >= .firstWord {
            level = .fullAyah
        }
        if level == .openingPhrase {
            let phraseCount = openingPhraseCount(for: words)
            if phraseCount >= words.count {
                level = .fullAyah
            }
        }
        if level == .locationCue && pageLabel == nil && ayah.ayah < 1 {
            level = .firstWord
        }

        switch level {
        case .covered:
            return HintPresentation(level: .covered, revealedSDKWords: 0, locationCue: nil, revealedText: "", countsAsFullReveal: false)
        case .locationCue:
            let cue = pageLabel.map { "\(ayah.ayah) · \($0)" } ?? "\(ayah.ayah)"
            return HintPresentation(level: .locationCue, revealedSDKWords: 0, locationCue: cue, revealedText: "", countsAsFullReveal: false)
        case .firstWord:
            let text = words[0]
            let full = words.count == 1
            return HintPresentation(
                level: full ? .fullAyah : .firstWord,
                revealedSDKWords: 1,
                locationCue: nil,
                revealedText: text,
                countsAsFullReveal: full
            )
        case .openingPhrase:
            let count = openingPhraseCount(for: words)
            let text = words.prefix(count).joined(separator: " ")
            return HintPresentation(level: .openingPhrase, revealedSDKWords: count, locationCue: nil, revealedText: text, countsAsFullReveal: count >= words.count)
        case .fullAyah:
            return HintPresentation(level: .fullAyah, revealedSDKWords: words.count, locationCue: nil, revealedText: ayah.text, countsAsFullReveal: true)
        }
    }

    static func nextLevel(after current: HintLevel, ayah: AyahRecord, pageLabel: String?) -> HintLevel {
        var candidate = HintLevel(rawValue: min(current.rawValue + 1, HintLevel.fullAyah.rawValue)) ?? .fullAyah
        let currentView = presentation(for: ayah, requested: current, pageLabel: pageLabel)
        while candidate < .fullAyah {
            let nextView = presentation(for: ayah, requested: candidate, pageLabel: pageLabel)
            if nextView.revealedSDKWords > currentView.revealedSDKWords || (nextView.locationCue != nil && currentView.locationCue == nil) || nextView.level == .fullAyah {
                return nextView.level
            }
            candidate = HintLevel(rawValue: candidate.rawValue + 1) ?? .fullAyah
        }
        return .fullAyah
    }

    /// A short opening phrase: the first two complete words, or the whole ayah when it is shorter.
    /// This is a memory cue, not a suggested stopping point.
    static func openingPhraseCount(for words: [String]) -> Int {
        min(2, words.count)
    }
}
