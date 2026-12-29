import XCTest
@testable import Wasl

final class ContentIntegrityTests: XCTestCase {
    func testBundledHafsEditionPassesIntegrityChecks() throws {
        let repository = try BundledEditionRepository.loadFromBundle(Bundle(for: AppModel.self))
        let bundle = try repository.bundle(for: "hafs-tanzil-uthmani-1.1")
        XCTAssertEqual(bundle.ayahs.count, 6236)
        XCTAssertEqual(bundle.surahs.count, 114)
        let mulk4 = try XCTUnwrap(bundle.ayahs.first { $0.surah == 67 && $0.ayah == 4 })
        let mulk5 = try XCTUnwrap(bundle.ayahs.first { $0.surah == 67 && $0.ayah == 5 })
        XCTAssertEqual(mulk4.tokens.map(\.text).joined(separator: " "), mulk4.text)
        XCTAssertEqual(mulk5.sdkWordCount, 12)
        XCTAssertEqual(mulk5.firstSDKWord, mulk5.sdkWords.first)
        let tawbah = try XCTUnwrap(bundle.ayahs.first { $0.surah == 9 && $0.ayah == 1 })
        XCTAssertFalse(tawbah.basmalaPrefix)
        let baqarah = try XCTUnwrap(bundle.ayahs.first { $0.surah == 2 && $0.ayah == 1 })
        XCTAssertTrue(baqarah.basmalaPrefix)
        XCTAssertEqual(baqarah.sdkWordCount, 1)
    }

    func testCoveredAccessibilityHidesDestinationWords() throws {
        let repository = try BundledEditionRepository.loadFromBundle(Bundle(for: AppModel.self))
        let bundle = try repository.bundle(for: "hafs-tanzil-uthmani-1.1")
        let ayah = try XCTUnwrap(bundle.ayahs.first { $0.surah == 67 && $0.ayah == 5 })
        let view = QuranCoverTextView()
        view.apply(
            ayah: ayah,
            fontSize: 32,
            revealedSDKWords: 0,
            hideAllSDKWords: true,
            highlightSDKWord: nil,
            ink: .black,
            cover: .gray
        )
        XCTAssertEqual(view.accessibilityLabel, String(localized: "Covered continuation"))
        XCTAssertFalse(view.accessibilityLabel?.contains(ayah.sdkWords[0]) ?? true)
    }
}
