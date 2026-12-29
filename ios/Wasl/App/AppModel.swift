import Combine
import Foundation
import SwiftData
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    @Published var languageOverride: String?
    @Published var selectedTab: AppTab = .today
    @Published var showSession = false
    @Published var loadError: String?

    let editions: BundledEditionRepository
    let progress: ProgressRepository
    let clock: Clock
    let session: SessionController
    let tips: TipStore
    let edition: EditionBundle
    private var sessionObservation: AnyCancellable?

    init(container: ModelContainer, clock: Clock = SystemClock()) throws {
        let repository = try BundledEditionRepository.loadFromBundle()
        self.editions = repository
        self.clock = clock
        let context = ModelContext(container)
        self.progress = ProgressRepository(context: context, clock: clock)
        let edition = try repository.bundle(for: "hafs-tanzil-uthmani-1.1")
        self.edition = edition
        let session = SessionController(edition: edition, progress: progress, clock: clock)
        self.session = session
        self.tips = TipStore(
            persist: { id, product in
                try ProgressRepository(context: context, clock: clock).persistTip(transactionID: id, productID: product)
            },
            alreadyProcessed: {
                ProgressRepository(context: context, clock: clock).processedTipIDs()
            }
        )
        tips.start()
        languageOverride = progress.preferences().language == "system" ? nil : progress.preferences().language
        sessionObservation = session.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }
    }

    var locale: Locale {
        if let languageOverride {
            return Locale(identifier: languageOverride)
        }
        return .autoupdatingCurrent
    }

    var layoutDirection: LayoutDirection {
        locale.language.languageCode?.identifier == "ar" ? .rightToLeft : .leftToRight
    }

    func dueCount() -> Int {
        let today = LocalDay.from(clock.now(), calendar: clock.calendar)
        return progress.reviewItems().filter { $0.dueDay <= today.value }.count
    }
}

enum AppTab: String, Hashable, CaseIterable {
    case today
    case practice
    case review
    case settings
}
