import SwiftUI

struct PracticeSetupView: View {
    @EnvironmentObject private var model: AppModel
    @State private var query = ""
    @State private var surah = 67
    @State private var startAyah = 1
    @State private var endAyah = 10
    @State private var mode: PracticeMode = .nextAyah
    @State private var voice = false

    var body: some View {
        NavigationStack {
            Form {
                TextField("Search by surah name or number", text: $query)
                Picker("Surah", selection: $surah) {
                    ForEach(filtered) { item in
                        Text("\(item.number). \(item.nameTransliterated) · \(item.nameArabic)").tag(item.number)
                    }
                }
                let count = model.edition.surahs.first { $0.number == surah }?.ayahCount ?? 1
                Stepper("Start ayah \(startAyah)", value: $startAyah, in: 1...count)
                Stepper("End ayah \(endAyah)", value: $endAyah, in: startAyah...count)
                Picker("Method", selection: $mode) {
                    Text("Follow").tag(PracticeMode.follow)
                    Text("From memory").tag(PracticeMode.fromMemory)
                    Text("Next ayah").tag(PracticeMode.nextAyah)
                }
                if model.edition.edition.capabilities.referenceAudio {
                    Text("Listen then recite")
                }
                Toggle("Follow my recitation", isOn: $voice)
                    .disabled(!model.edition.edition.capabilities.voiceTracking)
                Button("Begin") {
                    let end = mode == .nextAyah ? max(endAyah, startAyah + 1) : endAyah
                    model.progress.preferences().lastSurah = surah
                    model.progress.preferences().lastStartAyah = startAyah
                    model.progress.preferences().lastEndAyah = end
                    model.session.start(
                        range: PassageRange(surah: surah, startAyah: startAyah, endAyah: end),
                        mode: mode,
                        voice: voice
                    )
                }
                .disabled(mode == .nextAyah && endAyah <= startAyah)
            }
            .navigationTitle("Practice")
            .onChange(of: surah) { _, newValue in
                let count = model.edition.surahs.first { $0.number == newValue }?.ayahCount ?? 1
                startAyah = 1
                endAyah = min(10, count)
            }
        }
    }

    private var filtered: [SurahRecord] {
        model.edition.surahs.filter { SearchNormalizer.matches(query: query, surah: $0) }
    }
}
