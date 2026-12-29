# Wasl build status

Working name: Wasl. Existing Smart Management System files were preserved. App sources are under `ios/`.

## Environment

- Development VM for this run: Ubuntu 24.04, no Xcode.
- Build VM: macOS 26.6.2, Xcode 27.2 (27B52), iOS SDK 27.2, simulators `iPhone 27.2` and `iPad 27.2`.
- Deployment target: iOS 17.0.
- Tilawa pin: `https://github.com/yazinsai/tilawa` exact version `3.0.0` (commit `303064c98f3e0035a935f7eb7883effc75db336b`). The Swift guide labels the SDK experimental and not yet validated on an iPhone.

## Decisions

- Ship Hafs only. Qalun stays disabled until a verified edition, rights record, and reviewer sign-off exist.
- Display text is Tanzil Uthmani 1.1 with pause marks, sajdah signs, rub-el-hizb, and tatweel. Search keys are stored separately.
- Tilawa word IDs map onto Tanzil tokens after dropping markers and a leading basmala, except Al-Fatihah 1:1. The importer verified all 6236 ayahs against `ref-v6-45`.
- Voice uses custom `AVAudioEngine` capture because Tilawa’s microphone helper restarts after interruptions. Wasl requires an explicit resume.
- Tilawa telemetry is forced off. Pronunciation feedback stays off. Checker flags are shown only as “Check this word” and cannot by themselves lower mastery.
- Listen-then-recite is hidden: no licensed aligned audio is bundled.
- Tips are optional consumables and do not change any practice capability.
- Several App Store apps already use the name Wasl. Branding is provisional.

## Milestone checklist

| Milestone | Status | Evidence |
|---|---|---|
| 0 Technical proof | In progress | Tanzil sample and full text imported. Tilawa reference checksum matches. Real-device SDK test and offline relaunch are still blocked. |
| 1 Manual core | Implemented, awaiting Xcode test | Covered next-ayah flow, hint ladder, save, scheduler, restart persistence via SwiftData. |
| 2 Voice | Implemented behind capability checks | Tilawa adapter, custom capture, interruption pause, manual fallback. Device validation pending. |
| 3 Content | Hafs imported | 6236 ayahs, 114 surahs, word-map mismatches: 0. Qalun not enabled. |
| 4 Experience | Partial | Arabic/English strings, dark colors, iPad split view, history deletion. Device contrast, VoiceOver, and snapshots pending. |
| 5 Support | Implemented locally | StoreKit 2 consumables and local `.storekit` file. Sandbox and App Store Connect pending. |
| 6 Release | Blocked | No signing credentials, physical devices, teacher review, privacy audit of the built binary, or App Store submission. |

## Known failures and blocked checks

- This Ubuntu environment cannot compile SwiftUI or run `xcodebuild`.
- No physical iPhone or iPad is attached, so the first vertical slice on device is unproven.
- Official KFGQPC font download URLs returned HTML, not the font archive. The app falls back to the system Arabic font.
- Qualified reviewer sign-off is missing. The manifest records that gap and does not invent a reviewer name.
- `Package.resolved` will be committed after Xcode resolves Tilawa 3.0.0.
- No accuracy, false-flag, or latency numbers are claimed.

## Asset checksums

- Tanzil Uthmani download: `aa0bf9278a177a12e6d9bef621ce37a1d24fa35168b5ae9c13ebcbe01e3686cf`
- Tilawa `ref-v6-45.json`: `09d628ac59dde4dd5f2c6cb159a3019f1ac95761c012d2eea347991aadc8ee08`
