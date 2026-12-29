import Foundation
import SwiftData

@Model
final class PracticeSessionRecord {
    @Attribute(.unique) var id: UUID
    var editionID: String
    var surah: Int
    var startAyah: Int
    var endAyah: Int
    var mode: String
    var startedAt: Date
    var finishedAt: Date?
    var status: String

    init(id: UUID = UUID(), editionID: String, range: PassageRange, mode: PracticeMode, startedAt: Date) {
        self.id = id
        self.editionID = editionID
        self.surah = range.surah
        self.startAyah = range.startAyah
        self.endAyah = range.endAyah
        self.mode = mode.rawValue
        self.startedAt = startedAt
        self.status = SessionStatus.active.rawValue
    }
}

@Model
final class AttemptEntity {
    @Attribute(.unique) var id: UUID
    var sessionID: UUID
    var boundaryKey: String
    var time: Date
    var localDay: String
    var outcome: String
    var hintLevel: Int
    var evidenceSource: String
    var ignored: Bool

    init(_ record: AttemptRecord) {
        self.id = record.id
        self.sessionID = record.sessionID
        self.boundaryKey = record.boundaryKey
        self.time = record.time
        self.localDay = record.localDay
        self.outcome = record.outcome.rawValue
        self.hintLevel = record.hintLevel
        self.evidenceSource = record.evidenceSource.rawValue
        self.ignored = record.ignored
    }

    var record: AttemptRecord {
        AttemptRecord(
            id: id,
            sessionID: sessionID,
            boundaryKey: boundaryKey,
            time: time,
            localDay: localDay,
            outcome: AttemptOutcome(rawValue: outcome) ?? .unscored,
            hintLevel: hintLevel,
            evidenceSource: EvidenceSource(rawValue: evidenceSource) ?? .manual,
            ignored: ignored
        )
    }
}

@Model
final class ReviewItemEntity {
    @Attribute(.unique) var boundaryKey: String
    var stage: Int
    var dueDay: String
    var lastAttemptAt: Date?
    var pinned: Bool
    var lastHintLevel: Int

    init(_ state: ReviewItemState) {
        self.boundaryKey = state.boundaryKey
        self.stage = state.stage
        self.dueDay = state.dueDay
        self.lastAttemptAt = state.lastAttemptAt
        self.pinned = state.pinned
        self.lastHintLevel = state.lastHintLevel
    }

    var state: ReviewItemState {
        ReviewItemState(
            boundaryKey: boundaryKey,
            stage: stage,
            dueDay: dueDay,
            lastAttemptAt: lastAttemptAt,
            pinned: pinned,
            lastHintLevel: lastHintLevel
        )
    }
}

@Model
final class WordNoteEntity {
    var editionID: String
    var surah: Int
    var ayah: Int
    var word: Int
    var category: String
    var status: String
    var createdAt: Date

    init(editionID: String, word: WordID, category: String, createdAt: Date) {
        self.editionID = editionID
        self.surah = word.surah
        self.ayah = word.ayah
        self.word = word.word
        self.category = category
        self.status = "open"
        self.createdAt = createdAt
    }
}

@Model
final class ProcessedTipEntity {
    @Attribute(.unique) var transactionID: String
    var productID: String
    var processedAt: Date

    init(transactionID: String, productID: String, processedAt: Date) {
        self.transactionID = transactionID
        self.productID = productID
        self.processedAt = processedAt
    }
}

@Model
final class PreferencesEntity {
    var language: String
    var editionID: String
    var fontSize: Double
    var quietMode: Bool
    var pauseDelay: Double
    var remindersEnabled: Bool
    var keepScreenAwake: Bool
    var hasCompletedOnboarding: Bool
    var lastSurah: Int
    var lastStartAyah: Int
    var lastEndAyah: Int

    init() {
        self.language = "system"
        self.editionID = "hafs-tanzil-uthmani-1.1"
        self.fontSize = 32
        self.quietMode = true
        self.pauseDelay = 4
        self.remindersEnabled = false
        self.keepScreenAwake = false
        self.hasCompletedOnboarding = false
        self.lastSurah = 67
        self.lastStartAyah = 1
        self.lastEndAyah = 10
    }
}

enum Persistence {
    static let schema = Schema([
        PracticeSessionRecord.self,
        AttemptEntity.self,
        ReviewItemEntity.self,
        WordNoteEntity.self,
        ProcessedTipEntity.self,
        PreferencesEntity.self
    ])

    static func container(inMemory: Bool = false) throws -> ModelContainer {
        let configuration = ModelConfiguration(
            "WaslProgress",
            schema: schema,
            isStoredInMemoryOnly: inMemory
        )
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}

@MainActor
final class ProgressRepository {
    private let context: ModelContext
    private let clock: Clock

    init(context: ModelContext, clock: Clock) {
        self.context = context
        self.clock = clock
    }

    func preferences() -> PreferencesEntity {
        let descriptor = FetchDescriptor<PreferencesEntity>()
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }
        let created = PreferencesEntity()
        context.insert(created)
        try? context.save()
        return created
    }

    func attempts() -> [AttemptRecord] {
        let descriptor = FetchDescriptor<AttemptEntity>(sortBy: [SortDescriptor(\.time)])
        return ((try? context.fetch(descriptor)) ?? []).map(\.record)
    }

    func saveAttempt(_ record: AttemptRecord) throws {
        context.insert(AttemptEntity(record))
        try rebuildReviewItems()
        try context.save()
    }

    func ignoreAttempt(id: UUID) throws {
        let descriptor = FetchDescriptor<AttemptEntity>()
        if let entity = try context.fetch(descriptor).first(where: { $0.id == id }) {
            entity.ignored = true
            try rebuildReviewItems()
            try context.save()
        }
    }

    func removeBoundary(_ key: String) throws {
        let descriptor = FetchDescriptor<AttemptEntity>()
        for entity in try context.fetch(descriptor) where entity.boundaryKey == key {
            entity.ignored = true
        }
        try rebuildReviewItems()
        try context.save()
    }

    func reviewItems() -> [ReviewItemState] {
        let descriptor = FetchDescriptor<ReviewItemEntity>()
        return ((try? context.fetch(descriptor)) ?? []).map(\.state)
    }

    func rebuildReviewItems() throws {
        let replayed = Scheduler.replay(attempts: attempts(), calendar: clock.calendar)
        let existing = try context.fetch(FetchDescriptor<ReviewItemEntity>())
        for item in existing {
            context.delete(item)
        }
        for state in replayed.values {
            context.insert(ReviewItemEntity(state))
        }
    }

    func recordSession(_ session: PracticeSessionRecord) throws {
        context.insert(session)
        try context.save()
    }

    func finishSession(_ session: PracticeSessionRecord, status: SessionStatus) throws {
        session.finishedAt = clock.now()
        session.status = status.rawValue
        try context.save()
    }

    func processedTipIDs() -> Set<String> {
        let descriptor = FetchDescriptor<ProcessedTipEntity>()
        return Set(((try? context.fetch(descriptor)) ?? []).map(\.transactionID))
    }

    func persistTip(transactionID: String, productID: String) throws {
        if processedTipIDs().contains(transactionID) { return }
        context.insert(ProcessedTipEntity(transactionID: transactionID, productID: productID, processedAt: clock.now()))
        try context.save()
    }

    func deleteHistory() throws {
        for entity in try context.fetch(FetchDescriptor<AttemptEntity>()) { context.delete(entity) }
        for entity in try context.fetch(FetchDescriptor<ReviewItemEntity>()) { context.delete(entity) }
        for entity in try context.fetch(FetchDescriptor<PracticeSessionRecord>()) { context.delete(entity) }
        for entity in try context.fetch(FetchDescriptor<WordNoteEntity>()) { context.delete(entity) }
        try context.save()
    }

    func resetPreferences() throws {
        let prefs = preferences()
        prefs.language = "system"
        prefs.fontSize = 32
        prefs.quietMode = true
        prefs.pauseDelay = 4
        prefs.remindersEnabled = false
        prefs.keepScreenAwake = false
        try context.save()
    }
}
