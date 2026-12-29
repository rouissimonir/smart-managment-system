import SwiftUI

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        Group {
            if !model.progress.preferences().hasCompletedOnboarding {
                OnboardingView()
            } else if model.session.phase != .idle && model.session.phase != .results {
                SessionView()
            } else if model.session.phase == .results {
                ResultsView()
            } else if sizeClass == .regular {
                iPadShell()
            } else {
                phoneTabs()
            }
        }
        .waslBackground()
        .overlay(alignment: .top) {
            if let error = model.loadError {
                Text(error)
                    .padding()
                    .background(.thinMaterial)
            }
        }
    }

    private func phoneTabs() -> some View {
        TabView(selection: $model.selectedTab) {
            TodayView().tabItem { Label("Today", systemImage: "sun.max") }.tag(AppTab.today)
            PracticeSetupView().tabItem { Label("Practice", systemImage: "text.book.closed") }.tag(AppTab.practice)
            ReviewView().tabItem { Label("Review", systemImage: "list.bullet.rectangle") }.tag(AppTab.review)
            SettingsView().tabItem { Label("Settings", systemImage: "gearshape") }.tag(AppTab.settings)
        }
        .tint(.waslTeal)
    }

    private func iPadShell() -> some View {
        NavigationSplitView {
            List(AppTab.allCases, id: \.self, selection: $model.selectedTab) { tab in
                Label(tab.title, systemImage: tab.icon)
            }
            .navigationTitle("Wasl")
        } detail: {
            switch model.selectedTab {
            case .today: TodayView()
            case .practice: PracticeSetupView()
            case .review: ReviewView()
            case .settings: SettingsView()
            }
        }
    }
}

extension AppTab {
    var title: String {
        switch self {
        case .today: String(localized: "Today")
        case .practice: String(localized: "Practice")
        case .review: String(localized: "Review")
        case .settings: String(localized: "Settings")
        }
    }

    var icon: String {
        switch self {
        case .today: "sun.max"
        case .practice: "text.book.closed"
        case .review: "list.bullet.rectangle"
        case .settings: "gearshape"
        }
    }
}
