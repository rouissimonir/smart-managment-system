import Foundation

enum Scheduler {
    static let intervals = [1, 3, 7, 14, 30]

    static func interval(forStage stage: Int) -> Int {
        intervals[min(max(stage, 0), intervals.count - 1)]
    }

    /// Replays valid attempts in timestamp order. Ignored and uncertain attempts do not change scheduling.
    static func replay(attempts: [AttemptRecord], calendar: Calendar) -> [String: ReviewItemState] {
        var items: [String: ReviewItemState] = [:]
        var lastPositiveDay: [String: String] = [:]
        let ordered = attempts
            .filter { !$0.ignored && $0.outcome != .ignored && $0.outcome != .uncertain && $0.outcome != .unscored && $0.outcome != .interrupted }
            .sorted { lhs, rhs in
                if lhs.time != rhs.time { return lhs.time < rhs.time }
                return lhs.id.uuidString < rhs.id.uuidString
            }

        for attempt in ordered {
            var item = items[attempt.boundaryKey] ?? ReviewItemState(
                boundaryKey: attempt.boundaryKey,
                stage: 0,
                dueDay: attempt.localDay,
                lastAttemptAt: nil,
                pinned: false,
                lastHintLevel: 0
            )
            let day = LocalDay(value: attempt.localDay)
            switch attempt.outcome {
            case .independent:
                if lastPositiveDay[attempt.boundaryKey] == attempt.localDay {
                    item.lastAttemptAt = attempt.time
                    item.lastHintLevel = attempt.hintLevel
                } else {
                    let wait = interval(forStage: item.stage)
                    item.dueDay = day.adding(days: wait, calendar: calendar).value
                    item.stage = min(item.stage + 1, intervals.count - 1)
                    item.lastAttemptAt = attempt.time
                    item.lastHintLevel = attempt.hintLevel
                    lastPositiveDay[attempt.boundaryKey] = attempt.localDay
                }
            case .assisted, .practiceAgain:
                item.stage = 0
                item.dueDay = day.adding(days: 1, calendar: calendar).value
                item.lastAttemptAt = attempt.time
                item.lastHintLevel = attempt.hintLevel
            case .uncertain, .ignored, .interrupted, .unscored:
                break
            }
            items[attempt.boundaryKey] = item
        }
        return items
    }

    static func dueItems(
        _ items: [ReviewItemState],
        today: LocalDay,
        limit: Int
    ) -> [ReviewItemState] {
        items
            .filter { $0.dueDay <= today.value }
            .sorted { lhs, rhs in
                if lhs.dueDay != rhs.dueDay { return lhs.dueDay < rhs.dueDay }
                if lhs.lastHintLevel != rhs.lastHintLevel { return lhs.lastHintLevel > rhs.lastHintLevel }
                return (lhs.lastAttemptAt ?? .distantPast) < (rhs.lastAttemptAt ?? .distantPast)
            }
            .prefix(limit)
            .map { $0 }
    }

    /// After a successful continuation, vary the next start between the source ayah and one ayah earlier.
    static func nextStartAyah(
        sourceAyah: Int,
        knownStart: Int,
        preferEarlier: Bool
    ) -> Int {
        if preferEarlier && sourceAyah - 1 >= knownStart {
            return sourceAyah - 1
        }
        return sourceAyah
    }
}

enum ProductMetric {
    struct Result: Equatable {
        var independentFirstTries: Int
        var retestedAssisted: Int
        var pending: Int
    }

    /// Among previously assisted boundaries retested on a later day, how many were continued independently on the first try.
    static func laterIndependentRecall(attempts: [AttemptRecord]) -> Result {
        let valid = attempts.filter { !$0.ignored }.sorted { $0.time < $1.time }
        var firstAssistDay: [String: String] = [:]
        var laterFirst: [String: AttemptRecord] = [:]
        var pendingKeys = Set<String>()

        for attempt in valid {
            if attempt.outcome == .assisted || attempt.outcome == .practiceAgain {
                if firstAssistDay[attempt.boundaryKey] == nil {
                    firstAssistDay[attempt.boundaryKey] = attempt.localDay
                    pendingKeys.insert(attempt.boundaryKey)
                }
            }
            guard let assistDay = firstAssistDay[attempt.boundaryKey], attempt.localDay > assistDay else { continue }
            if laterFirst[attempt.boundaryKey] == nil {
                laterFirst[attempt.boundaryKey] = attempt
                pendingKeys.remove(attempt.boundaryKey)
            }
        }

        let successes = laterFirst.values.filter { $0.outcome == .independent && $0.hintLevel == 0 }.count
        return Result(
            independentFirstTries: successes,
            retestedAssisted: laterFirst.count,
            pending: pendingKeys.count
        )
    }
}
