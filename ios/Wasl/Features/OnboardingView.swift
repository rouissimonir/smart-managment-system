import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject private var model: AppModel
    @State private var step = 0
    @State private var surah = 67
    @State private var startAyah = 1
    @State private var endAyah = 10
    @State private var voice = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Button("English") { setLanguage("en") }
                    Button("العربية") { setLanguage("ar") }
                }
                .buttonStyle(.bordered)

                switch step {
                case 0:
                    Text("Remember what comes next.")
                        .font(.largeTitle.weight(.semibold))
                    Text("Practice the exact places where you lose your way, with as little help as you need.")
                    Text("Quran text stays right to left in every language.")
                        .foregroundStyle(.secondary)
                case 1:
                    Text("Which riwayah do you read?")
                        .font(.title.weight(.semibold))
                    ForEach(model.editions.installedEditions(), id: \.id) { edition in
                        VStack(alignment: .leading) {
                            Text("Hafs")
                                .font(.headline)
                            Text(edition.capabilities.voiceTracking
                                 ? String(localized: "Manual practice is available. Voice following can be downloaded later and stays on this device.")
                                 : String(localized: "Manual practice only."))
                            Text(edition.reviewStatus)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.waslTeal.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                    }
                    Text("Qalun stays unavailable until a verified edition is reviewed.")
                        .font(.footnote)
                default:
                    Text("Choose a familiar passage")
                        .font(.title.weight(.semibold))
                    Picker("Surah", selection: $surah) {
                        ForEach(model.edition.surahs) { item in
                            Text("\(item.number). \(item.nameTransliterated)").tag(item.number)
                        }
                    }
                    let count = model.edition.surahs.first { $0.number == surah }?.ayahCount ?? 1
                    Stepper("Start \(startAyah)", value: $startAyah, in: 1...count)
                    Stepper("End \(endAyah)", value: $endAyah, in: startAyah...count)
                    Text("Wasl processes recitation on this device. The first voice model download is about 42 MB.")
                        .font(.footnote)
                    Button("Practice without microphone") {
                        finish(voice: false)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.waslTeal)
                    Button("Follow my recitation") {
                        finish(voice: true)
                    }
                    .disabled(!model.edition.edition.capabilities.voiceTracking)
                }

                Spacer()
                if step < 2 {
                    Button("Continue") { step += 1 }
                        .buttonStyle(.borderedProminent)
                        .tint(.waslTeal)
                }
            }
            .padding(24)
            .navigationTitle("Wasl")
        }
    }

    private func setLanguage(_ code: String) {
        model.languageOverride = code
        model.progress.preferences().language = code
    }

    private func finish(voice: Bool) {
        let prefs = model.progress.preferences()
        prefs.hasCompletedOnboarding = true
        prefs.lastSurah = surah
        prefs.lastStartAyah = startAyah
        prefs.lastEndAyah = max(endAyah, startAyah + 1)
        model.objectWillChange.send()
        model.session.start(
            range: PassageRange(surah: surah, startAyah: startAyah, endAyah: max(endAyah, startAyah + 1)),
            mode: .nextAyah,
            voice: voice
        )
    }
}
