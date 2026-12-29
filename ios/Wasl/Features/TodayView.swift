import SwiftUI

struct TodayView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text("Hafs")
                        .font(.headline)
                    Spacer()
                    Text(passageLabel)
                        .foregroundStyle(.secondary)
                }
                let due = model.dueCount()
                VStack(alignment: .leading, spacing: 12) {
                    if due > 0 {
                        Text("\(due) transitions ready")
                            .font(.title.weight(.semibold))
                    } else {
                        Text("Nothing is due. You can still practice a passage.")
                            .font(.title3)
                    }
                    Button("Start") { startDueOrLast() }
                        .buttonStyle(.borderedProminent)
                        .tint(.waslTeal)
                        .frame(maxWidth: .infinity, minHeight: 44)
                    Button("Resume") { startLast() }
                        .frame(minHeight: 44)
                    Button("Choose a passage") { model.selectedTab = .practice }
                        .frame(minHeight: 44)
                }
                .padding()
                .background(Color.waslTeal.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
                Spacer()
            }
            .padding(24)
            .navigationTitle("Today")
        }
    }

    private var passageLabel: String {
        let prefs = model.progress.preferences()
        let name = model.edition.surahs.first { $0.number == prefs.lastSurah }?.nameTransliterated ?? ""
        return "\(name) \(prefs.lastStartAyah)–\(prefs.lastEndAyah)"
    }

    private func startDueOrLast() {
        let today = LocalDay.from(model.clock.now(), calendar: model.clock.calendar)
        let due = Scheduler.dueItems(model.progress.reviewItems(), today: today, limit: 5)
        if let first = due.first, let boundary = BoundaryID(key: first.boundaryKey) {
            model.session.start(
                range: PassageRange(surah: boundary.surah, startAyah: boundary.fromAyah, endAyah: boundary.toAyah),
                mode: .nextAyah,
                voice: false
            )
        } else {
            startLast()
        }
    }

    private func startLast() {
        let prefs = model.progress.preferences()
        model.session.start(
            range: PassageRange(surah: prefs.lastSurah, startAyah: prefs.lastStartAyah, endAyah: prefs.lastEndAyah),
            mode: .nextAyah,
            voice: false
        )
    }
}
