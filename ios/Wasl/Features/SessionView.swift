import SwiftUI
import UIKit

struct SessionView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let session = model.session
        VStack(spacing: 16) {
            HStack {
                Button("Close") { session.showCloseChoices = true }
                Spacer()
                VStack {
                    Text(title)
                        .font(.headline)
                    Text(session.listening ? "Hafs · Listening" : "Hafs · Manual")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(session.phase == .interrupted ? "Resume" : "Pause") {
                    if session.phase == .interrupted {
                        session.resumeAfterInterruption()
                    } else {
                        session.pause()
                    }
                }
            }
            .padding(.horizontal)

            if session.phase == .preparing {
                ProgressView(value: session.downloadProgress)
                Text("Preparing on-device voice following")
            }

            if let source = session.source {
                QuranTextView(
                    ayah: source,
                    fontSize: model.progress.preferences().fontSize,
                    revealedSDKWords: source.sdkWordCount,
                    hideAllSDKWords: false,
                    highlightSDKWord: session.highlightedWord,
                    ink: ink,
                    cover: cover
                )
                .frame(minHeight: 80)
            }

            destinationBlock

            if session.listening {
                Label("Listening", systemImage: "mic.fill")
                    .accessibilityLabel("Listening")
                Button("Stop listening") { session.pause() }
                    .frame(minHeight: 44)
            }

            if !session.voiceFlags.isEmpty {
                Text("Check this word.")
                    .font(.footnote)
                Text("Review with your teacher.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HStack {
                Button("Hint") { session.tapHint() }
                    .frame(minWidth: 88, minHeight: 44)
                    .background(session.emphasizeHint ? Color.waslGold.opacity(0.25) : Color.clear, in: Capsule())
                Button("Save place") { session.savePlace() }
                    .frame(minHeight: 44)
                Button("Reveal") { session.reveal() }
                    .frame(minHeight: 44)
            }
            .buttonStyle(.bordered)

            if session.mode == .nextAyah || session.needsSelfAssessment || session.phase == .manualPractice {
                HStack {
                    Button("I remembered") { session.remembered() }
                        .buttonStyle(.borderedProminent)
                        .tint(.waslTeal)
                    Button("Practice again") { session.practiceAgain() }
                }
                .frame(minHeight: 44)
            }

            Button("Finish") { session.finish() }
                .padding(.bottom)
        }
        .padding(.top)
        .confirmationDialog("Leave this attempt?", isPresented: Binding(
            get: { session.showCloseChoices },
            set: { session.showCloseChoices = $0 }
        )) {
            Button("Save and exit") { session.saveAndExit() }
            Button("Discard attempt", role: .destructive) { session.discardAttempt() }
            Button("Continue", role: .cancel) { session.continueFromClose() }
        }
        .onAppear {
            if model.progress.preferences().keepScreenAwake {
                UIApplication.shared.isIdleTimerDisabled = true
            }
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .accessibilityAction(named: "Reveal continuation") {
            session.reveal()
        }
    }

    @ViewBuilder
    private var destinationBlock: some View {
        let session = model.session
        if session.mode == .follow, let destination = session.destination {
            QuranTextView(
                ayah: destination,
                fontSize: model.progress.preferences().fontSize,
                revealedSDKWords: destination.sdkWordCount,
                hideAllSDKWords: false,
                highlightSDKWord: nil,
                ink: ink,
                cover: cover
            )
        } else if let destination = session.destination {
            let page = destination.page.map { "Page \($0)" }
            let presentation = HintLadder.presentation(for: destination, requested: session.hint, pageLabel: page)
            if let cue = presentation.locationCue {
                Text(cue)
                    .font(.headline)
                    .accessibilityLabel("Location cue \(cue)")
            }
            QuranTextView(
                ayah: destination,
                fontSize: model.progress.preferences().fontSize,
                revealedSDKWords: presentation.revealedSDKWords,
                hideAllSDKWords: presentation.revealedSDKWords == 0,
                highlightSDKWord: nil,
                ink: ink,
                cover: cover
            )
            .frame(minHeight: 88)
            .accessibilityHint("Covered text stays hidden until you reveal it.")
        }
    }

    private var title: String {
        let name = model.edition.surahs.first { $0.number == model.session.range.surah }?.nameTransliterated ?? ""
        return "\(name) \(model.session.range.startAyah)–\(model.session.range.endAyah)"
    }

    private var ink: UIColor {
        scheme == .dark
            ? UIColor(red: 242 / 255, green: 239 / 255, blue: 229 / 255, alpha: 1)
            : UIColor(red: 22 / 255, green: 47 / 255, blue: 43 / 255, alpha: 1)
    }

    private var cover: UIColor {
        scheme == .dark
            ? UIColor(white: 1, alpha: 0.16)
            : UIColor(red: 22 / 255, green: 47 / 255, blue: 43 / 255, alpha: 0.14)
    }
}
