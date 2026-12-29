# Wasl — وَصْل

Native iPhone and iPad app for remembering the next ayah. Working name only: several App Store listings already use “Wasl”, so branding still needs an availability and trademark check.

The existing Smart Management System in this repository is unchanged. The iOS app lives under `ios/`.

## What this build does

- Manual Hafs practice with covered continuations, a five-level hint ladder, saved transitions, and local scheduling.
- Full Tanzil Uthmani 1.1 import, stored verbatim, with a separate search key and a Tilawa word map.
- Optional on-device Hafs voice following through Tilawa 3.0.0, with telemetry disabled and pronunciation checks off.
- Arabic and English interface strings. Quran text stays right to left.
- Optional consumable tips in Settings. Tips unlock nothing.

Qalun is not enabled. No verified Qalun edition with redistribution rights and reviewer sign-off is bundled. Reference recitation is hidden because no matching audio rights are recorded. The KFGQPC Quran typeface is not bundled: the official download URL did not return the font file from this environment, so the app uses the system Arabic font until a verified file is added.

## Setup

Requires macOS and Xcode with an iOS 17 or later SDK. This project was prepared for the iOS 17 deployment target. It was built and tested with Xcode 27.2 and the iOS 27.2 simulator SDK. Verify the installed Xcode before archiving.

```bash
cd ios
xcodebuild -resolvePackageDependencies -project Wasl.xcodeproj -scheme Wasl
xcodebuild -project Wasl.xcodeproj -scheme Wasl -destination 'platform=iOS Simulator,name=iPhone 27.2' build
```

Open `ios/Wasl.xcodeproj` in Xcode, select the shared `Wasl` scheme, and run on an iPhone or iPad simulator. The scheme uses `Wasl/Resources/Wasl.storekit` for local tip testing. Do not make real purchases during development.

## Content import

The read-only bundle is generated from the Tanzil download. Do not edit verse text by hand.

```bash
python3 ios/Tools/import_hafs.py \
  --tanzil path/to/quran-uthmani.txt \
  --metadata path/to/quran-data.xml \
  --tilawa-ref path/to/ref-v6-45.json \
  --out ios/Wasl/Resources/Content
```

The importer checks the Tanzil SHA-256 `aa0bf9278a177a12e6d9bef621ce37a1d24fa35168b5ae9c13ebcbe01e3686cf` and the Tilawa reference SHA-256 `09d628ac59dde4dd5f2c6cb159a3019f1ac95761c012d2eea347991aadc8ee08`. Display tokens keep pause marks. Tilawa word indices skip those marks and skip a leading basmala except in Al-Fatihah 1:1. Surahs 95 and 97 use `بِّسْمِ` in that prefix.

Tanzil text is CC BY 3.0, verbatim only. Credit the Tanzil Project and link to https://tanzil.net. The copyright notice is in `Wasl/Resources/Content/TANZIL-NOTICE.txt`.

## Model provisioning

Voice following is off until the learner chooses it. The first use downloads the Tilawa v6 Lite set, about 41.7 MB, from `https://tilawa.dev/v6/`. The adapter pins Tilawa 3.0.0 and sets `telemetry: false`. Models are cached under the app Caches directory. After cache eviction the next voice session downloads them again. Manual practice works with no download.

Microphone permission is requested only after an explicit voice action. Denial falls back to manual practice.

The Tilawa Swift microphone helper restarts itself after interruptions. Wasl therefore captures with `AVAudioEngine` and `pushAudio`, stops on interruption, and waits for an explicit resume into a new segment.

## Tests

```bash
cd ios
xcodebuild test -project Wasl.xcodeproj -scheme Wasl -destination 'platform=iOS Simulator,name=iPhone 27.2'
```

On Xcode 27.2, that test command passed 18 unit tests and the manual onboarding UI test. Unit tests cover scheduling, attempt classification, hint skipping, and content integrity. Simulated recitation events belong only in previews and test targets. If package resolution hangs on keychain authorization, retry with `-packageAuthorizationProvider netrc`.

## Asset provenance

| Asset | Source | Rights | Status |
|---|---|---|---|
| Hafs Uthmani text | Tanzil Project 1.1 | CC BY 3.0, verbatim | Imported, checksum recorded, qualified reviewer sign-off pending |
| Surah and page metadata | Tanzil `quran-data.xml` | Tanzil metadata | Bundled for names and page cues |
| Tilawa word map | `ref-v6-45.json` | Tanzil text plus Tilawa annotations | Used only to map SDK words onto display tokens |
| Tilawa SDK and models | yazinsai/tilawa v3.0.0 | MIT for SDK and weights | Pinned; telemetry disabled in the app |
| Quran typeface | KFGQPC | Publisher license | Not bundled; official file was not retrieved |
| App icon | Original 1024×1024 artwork in `Assets.xcassets` | Project original | Bundled; App Store marketing screenshots still needed |
| Qalun text and audio | — | — | Not enabled |
| Reference recitation | — | — | Not enabled |

## Outstanding device checks

These remain blocked until a physical device, signing credentials, and a qualified reviewer are available:

- First vertical slice on an actual iPhone, including airplane-mode reopen.
- Oldest supported iPhone, a recent iPhone, and an iPad: cold start, memory, thermals, 20-minute session.
- Speaker, wired, and Bluetooth audio, calls, lock screen, and noisy rooms.
- Teacher-reviewed pilot and false-flag counts. Those numbers are targets, not measurements.
- App Store Connect products, agreements, signed archive, screenshots, and App Review notes.
- Qualified review of the Hafs rendering, including shadda, dagger alif, pause signs, and page boundaries.

The app assists revision. It does not certify tajweed or replace a qualified teacher.
