import CryptoKit
import Foundation

struct EditionManifest: Codable, Sendable {
    var id: String
    var version: String
    var riwayah: String
    var publisher: String
    var sourceURL: String
    var rights: String
    var attribution: String
    var checksum: String
    var verseNumbering: String
    var font: String
    var reviewerSignOff: String?
    var reviewStatus: String
    var capabilities: EditionCapabilities
}

struct EditionCapabilities: Codable, Sendable {
    var manualPractice: Bool
    var voiceTracking: Bool
    var referenceAudio: Bool
    var pronunciationFeedback: Bool
}

struct SurahRecord: Codable, Hashable, Sendable, Identifiable {
    var number: Int
    var ayahCount: Int
    var nameArabic: String
    var nameTransliterated: String
    var nameEnglish: String
    var revelation: String
    var id: Int { number }
}

struct TokenRecord: Codable, Hashable, Sendable {
    var text: String
    var kind: String
    var utf16Start: Int
    var utf16Length: Int
    var sdkWord: Int?
}

struct AyahRecord: Codable, Hashable, Sendable, Identifiable {
    var surah: Int
    var ayah: Int
    var text: String
    var sha256: String
    var searchKey: String
    var page: Int?
    var basmalaPrefix: Bool
    var tokens: [TokenRecord]
    var sdkWordCount: Int

    var id: String { "\(surah):\(ayah)" }

    var sdkWords: [String] {
        tokens.compactMap { token in
            guard token.kind == "word", token.sdkWord != nil else { return nil }
            return token.text
        }
    }

    var lastSDKWord: String? { sdkWords.last }
    var firstSDKWord: String? { sdkWords.first }
}

struct EditionBundle: Codable, Sendable {
    var edition: EditionManifest
    var surahs: [SurahRecord]
    var ayahs: [AyahRecord]
}

protocol EditionRepository: Sendable {
    func installedEditions() -> [EditionManifest]
    func bundle(for editionID: String) throws -> EditionBundle
}

enum EditionStoreError: Error {
    case missing
    case decode
    case integrity(String)
}

final class BundledEditionRepository: EditionRepository, @unchecked Sendable {
    private let bundles: [String: EditionBundle]

    init(bundles: [EditionBundle]) {
        self.bundles = Dictionary(uniqueKeysWithValues: bundles.map { ($0.edition.id, $0) })
    }

    static func loadFromBundle(_ bundle: Bundle = .main) throws -> BundledEditionRepository {
        guard let url = bundle.url(forResource: "hafs-tanzil-uthmani-1.1", withExtension: "json", subdirectory: "Content")
                ?? bundle.url(forResource: "hafs-tanzil-uthmani-1.1", withExtension: "json") else {
            throw EditionStoreError.missing
        }
        let data = try Data(contentsOf: url)
        let decoded = try JSONDecoder().decode(EditionBundle.self, from: data)
        try AssetValidator.validate(decoded)
        return BundledEditionRepository(bundles: [decoded])
    }

    func installedEditions() -> [EditionManifest] {
        bundles.values.map(\.edition).sorted { $0.id < $1.id }
    }

    func bundle(for editionID: String) throws -> EditionBundle {
        guard let bundle = bundles[editionID] else { throw EditionStoreError.missing }
        return bundle
    }
}

enum AssetValidator {
    static func validate(_ bundle: EditionBundle) throws {
        guard bundle.ayahs.count == 6236 else {
            throw EditionStoreError.integrity("Expected 6236 ayahs")
        }
        guard bundle.surahs.count == 114 else {
            throw EditionStoreError.integrity("Expected 114 surahs")
        }
        var seen = Set<String>()
        for ayah in bundle.ayahs {
            let key = ayah.id
            if !seen.insert(key).inserted {
                throw EditionStoreError.integrity("Duplicate ayah \(key)")
            }
            let reconstructed = ayah.tokens.map(\.text).joined(separator: " ")
            if reconstructed != ayah.text {
                throw EditionStoreError.integrity("Token round-trip failed at \(key)")
            }
            let digest = SHA256.hex(ayah.text)
            if digest != ayah.sha256 {
                throw EditionStoreError.integrity("Hash mismatch at \(key)")
            }
            let sdkWords = ayah.tokens.compactMap(\.sdkWord)
            if sdkWords != Array(1...max(ayah.sdkWordCount, 0)) && !(ayah.sdkWordCount == 0 && sdkWords.isEmpty) {
                if ayah.sdkWordCount > 0 && sdkWords != Array(1...ayah.sdkWordCount) {
                    throw EditionStoreError.integrity("SDK word map is not contiguous at \(key)")
                }
            }
        }
        if bundle.edition.riwayah != "hafs" {
            throw EditionStoreError.integrity("Only the reviewed Hafs import is enabled")
        }
    }
}

enum SHA256 {
    static func hex(_ text: String) -> String {
        let digest = CryptoKit.SHA256.hash(data: Data(text.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}

enum WordMap {
    static func displayRange(for word: WordID, in ayah: AyahRecord) -> TokenRecord? {
        ayah.tokens.first { $0.sdkWord == word.word }
    }

    static func sdkWord(surah: Int, ayah: Int, word: Int, editionID: String) -> WordID {
        WordID(editionID: editionID, surah: surah, ayah: ayah, word: word)
    }
}

enum SearchNormalizer {
    static func matches(query: String, surah: SurahRecord) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return true }
        if String(surah.number) == trimmed { return true }
        let folded = trimmed.lowercased()
        return surah.nameEnglish.lowercased().contains(folded)
            || surah.nameTransliterated.lowercased().contains(folded)
            || surah.nameArabic.contains(trimmed)
    }
}
