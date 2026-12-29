import SwiftData
import SwiftUI

@main
struct WaslApp: App {
    private let container: ModelContainer
    @StateObject private var model: AppModel

    init() {
        let container: ModelContainer
        do {
            container = try Persistence.container()
        } catch {
            container = try! Persistence.container(inMemory: true)
        }
        self.container = container
        do {
            _model = StateObject(wrappedValue: try AppModel(container: container))
        } catch {
            let fallback = try! AppModel(container: try! Persistence.container(inMemory: true))
            fallback.loadError = String(localized: "The Quran edition could not be loaded.")
            _model = StateObject(wrappedValue: fallback)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .environment(\.locale, model.locale)
                .environment(\.layoutDirection, model.layoutDirection)
                .modelContainer(container)
        }
    }
}
