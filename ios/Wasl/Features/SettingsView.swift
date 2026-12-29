import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var confirmHistory = false
    @State private var confirmAssets = false
    @State private var confirmPrefs = false
    @State private var showSupport = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Reading") {
                    Picker("Language", selection: languageBinding) {
                        Text("System").tag("system")
                        Text("English").tag("en")
                        Text("العربية").tag("ar")
                    }
                    Stepper(
                        "Quran text size \(Int(model.progress.preferences().fontSize))",
                        value: fontBinding,
                        in: 24...48,
                        step: 1
                    )
                    Toggle("Quiet mode", isOn: quietBinding)
                    Toggle("Keep screen awake during practice", isOn: awakeBinding)
                }
                Section("Privacy") {
                    Text("Practice stays on this device. There is no account, advertising, or remote analytics. Device backups may include local practice history. Downloaded voice models stay in caches and are excluded from backup when the system clears them.")
                    Button("Delete practice history", role: .destructive) { confirmHistory = true }
                    Button("Delete downloaded assets", role: .destructive) { confirmAssets = true }
                    Button("Reset preferences", role: .destructive) { confirmPrefs = true }
                }
                Section("Text") {
                    Text(model.edition.edition.attribution)
                    Link("Tanzil Project", destination: URL(string: "https://tanzil.net")!)
                    Text("Report a text issue with the edition and verse reference. Audio is not attached.")
                    Text(model.edition.edition.reviewStatus)
                        .font(.footnote)
                }
                Section {
                    Button("Support Wasl") { showSupport = true }
                }
            }
            .navigationTitle("Settings")
            .sheet(isPresented: $showSupport) { SupportView() }
            .confirmationDialog("Delete practice history?", isPresented: $confirmHistory) {
                Button("Delete history", role: .destructive) { try? model.progress.deleteHistory() }
            }
            .confirmationDialog("Delete downloaded assets?", isPresented: $confirmAssets) {
                Button("Delete downloads", role: .destructive) {
                    let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
                    try? FileManager.default.removeItem(at: caches.appendingPathComponent("tilawa"))
                }
            }
            .confirmationDialog("Reset preferences?", isPresented: $confirmPrefs) {
                Button("Reset", role: .destructive) { try? model.progress.resetPreferences() }
            }
        }
    }

    private var languageBinding: Binding<String> {
        Binding(
            get: { model.progress.preferences().language },
            set: {
                model.progress.preferences().language = $0
                model.languageOverride = $0 == "system" ? nil : $0
            }
        )
    }

    private var fontBinding: Binding<Double> {
        Binding(
            get: { model.progress.preferences().fontSize },
            set: { model.progress.preferences().fontSize = $0 }
        )
    }

    private var quietBinding: Binding<Bool> {
        Binding(
            get: { model.progress.preferences().quietMode },
            set: { model.progress.preferences().quietMode = $0 }
        )
    }

    private var awakeBinding: Binding<Bool> {
        Binding(
            get: { model.progress.preferences().keepScreenAwake },
            set: { model.progress.preferences().keepScreenAwake = $0 }
        )
    }
}

struct SupportView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Wasl is free. If it helps your revision, you can make a one-time contribution toward development. Every feature is available whether you contribute or not.")
                if model.tips.products.isEmpty {
                    Text(model.tips.statusMessage ?? String(localized: "Loading support options…"))
                }
                ForEach(model.tips.products, id: \.id) { product in
                    Button("\(product.displayName) · \(product.displayPrice)") {
                        Task { await model.tips.purchase(product) }
                    }
                    .disabled(model.tips.purchaseInFlight)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .buttonStyle(.bordered)
                }
                if model.tips.pending {
                    Text("The contribution is pending approval.")
                }
                if model.tips.thankYou {
                    Text("Thank you for supporting development.")
                }
                Spacer()
            }
            .padding(24)
            .navigationTitle("Support Wasl")
            .toolbar { Button("Close") { dismiss() } }
            .task { await model.tips.loadProducts() }
        }
    }
}
