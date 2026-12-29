import SwiftData
import SwiftUI

@main
struct WaslApp: App {
    private let container: ModelContainer
    @StateObject private var model: AppModel

    init() {
        let container: ModelContainer
        let uiTesting = ProcessInfo.processInfo.arguments.contains("-ui-testing")
        do {
            container = try Persistence.container(inMemory: uiTesting)
        } catch {
            container = try! Persistence.container(inMemory: true)
        }
        self.container = container
        do {
            let loaded = try AppModel(container: container)
            _model = StateObject(wrappedValue: loaded)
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
