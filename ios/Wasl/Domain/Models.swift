import Foundation

enum Riwayah: String, Codable, CaseIterable, Sendable {
    case hafs
    case qalun
}

enum PracticeMode: String, Codable, CaseIterable, Sendable {
    case follow
    case fromMemory
    case nextAyah
    case listenThenRecite
}

enum SessionStatus: String, Codable, Sendable {
    case active
    case paused
    case finished
    case discarded
}

enum AttemptOutcome: String, Codable, Sendable {
    case independent
    case assisted
    case practiceAgain
    case uncertain
    case ignored
    case interrupted
    case unscored
}

enum EvidenceSource: String, Codable, Sendable {
    case manual
    case voice
}

enum HintLevel: Int, Codable, CaseIterable, Comparable, Sendable {
    case covered = 0
    case locationCue = 1
    case firstWord = 2
    case openingPhrase = 3
    case fullAyah = 4

    static func < (lhs: HintLevel, rhs: HintLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

struct WordID: Hashable, Codable, Sendable {
    var editionID: String
    var surah: Int
    var ayah: Int
    /// 1-based Tilawa/SDK word index. Display-only tokens such as a leading basmala have no SDK word.
    var word: Int
}

struct BoundaryID: Hashable, Codable, Sendable {
    var editionID: String
    var editionVersion: String
    var surah: Int
    var fromAyah: Int
    var toAyah: Int

    var key: String {
        "\(editionID)|\(editionVersion)|\(surah)|\(fromAyah)|\(toAyah)"
    }

    init(editionID: String, editionVersion: String, surah: Int, fromAyah: Int, toAyah: Int) {
        precondition(toAyah == fromAyah + 1, "v1 transitions stay inside one surah and join adjacent ayahs")
        self.editionID = editionID
        self.editionVersion = editionVersion
        self.surah = surah
        self.fromAyah = fromAyah
        self.toAyah = toAyah
    }

    init?(key: String) {
        let parts = key.split(separator: "|")
        guard parts.count == 5,
              let surah = Int(parts[2]),
              let from = Int(parts[3]),
              let to = Int(parts[4]) else { return nil }
        self.init(
            editionID: String(parts[0]),
            editionVersion: String(parts[1]),
            surah: surah,
            fromAyah: from,
            toAyah: to
        )
    }
}

struct PassageRange: Hashable, Codable, Sendable {
    var surah: Int
    var startAyah: Int
    var endAyah: Int

    var isValid: Bool { startAyah >= 1 && endAyah >= startAyah }

    func contains(ayah: Int) -> Bool {
        ayah >= startAyah && ayah <= endAyah
    }

    var boundaries: [(Int, Int)] {
        guard endAyah > startAyah else { return [] }
        return (startAyah..<endAyah).map { ($0, $0 + 1) }
    }
}

struct AttemptRecord: Hashable, Codable, Sendable, Identifiable {
    var id: UUID
    var sessionID: UUID
    var boundaryKey: String
    var time: Date
    var localDay: String
    var outcome: AttemptOutcome
    var hintLevel: Int
    var evidenceSource: EvidenceSource
    var ignored: Bool
}

struct ReviewItemState: Hashable, Codable, Sendable {
    var boundaryKey: String
    var stage: Int
    var dueDay: String
    var lastAttemptAt: Date?
    var pinned: Bool
    var lastHintLevel: Int
}

struct LocalDay: Hashable, Codable, Sendable, Comparable {
    var value: String

    static func < (lhs: LocalDay, rhs: LocalDay) -> Bool { lhs.value < rhs.value }

    static func from(_ date: Date, calendar: Calendar) -> LocalDay {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let year = parts.year ?? 1970
        let month = parts.month ?? 1
        let day = parts.day ?? 1
        return LocalDay(value: String(format: "%04d-%02d-%02d", year, month, day))
    }

    func adding(days: Int, calendar: Calendar) -> LocalDay {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        guard let date = formatter.date(from: value),
              let next = calendar.date(byAdding: .day, value: days, to: date) else {
            return self
        }
        return LocalDay.from(next, calendar: calendar)
    }
}

protocol Clock: Sendable {
    func now() -> Date
    var calendar: Calendar { get }
}

struct SystemClock: Clock {
    var calendar: Calendar
    init(calendar: Calendar = .current) {
        self.calendar = calendar
    }
    func now() -> Date { Date() }
}

struct FixedClock: Clock {
    var instant: Date
    var calendar: Calendar
    func now() -> Date { instant }
}
