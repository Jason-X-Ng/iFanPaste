import CryptoKit
import Foundation
import XCTest
@testable import iFanPasteCore

final class iFanPasteCoreTests: XCTestCase {

    func testAES256GCMRoundTripAndTamperRejection() throws {
        let key = SymmetricKey(size: .bits256)
        let secret = Data("Super secret clipboard snippet 🔐".utf8)

        let encrypted = try CryptoVault.encrypt(secret, using: key)
        XCTAssertNotEqual(encrypted, secret)
        XCTAssertEqual(encrypted.prefix(4), Data("IFP1".utf8))

        let decrypted = try CryptoVault.decrypt(encrypted, using: key)
        XCTAssertEqual(decrypted, secret)

        // Wrong key must fail
        let wrongKey = SymmetricKey(size: .bits256)
        XCTAssertThrowsError(try CryptoVault.decrypt(encrypted, using: wrongKey))

        // Corrupted ciphertext must fail
        var tampered = encrypted
        tampered[tampered.count - 1] ^= 0xFF
        XCTAssertThrowsError(try CryptoVault.decrypt(tampered, using: key))
    }

    func testPassphraseKeyDerivationDeterminism() throws {
        let k1 = try CryptoVault.deriveSyncKey(passphrase: "aqua-graphite-2026", rounds: 10_000)
        let k2 = try CryptoVault.deriveSyncKey(passphrase: "aqua-graphite-2026", rounds: 10_000)
        let k3 = try CryptoVault.deriveSyncKey(passphrase: "different-passphrase", rounds: 10_000)

        let payload = Data("Synced across Macs".utf8)
        let enc = try CryptoVault.encrypt(payload, using: k1)
        let dec = try CryptoVault.decrypt(enc, using: k2)
        XCTAssertEqual(dec, payload)
        XCTAssertThrowsError(try CryptoVault.decrypt(enc, using: k3))
    }

    func testContentClassifierDetectsColorLinkCodeAndText() {
        let (colorKind, hex) = ContentClassifier.classifyText("#f90", hasRTF: false)
        XCTAssertEqual(colorKind, .color)
        XCTAssertEqual(hex, "#FF9900")

        let (linkKind, _) = ContentClassifier.classifyText("https://github.com/ifanpaste/iFanPaste", hasRTF: false)
        XCTAssertEqual(linkKind, .link)

        let swiftSnippet = """
        import SwiftUI
        func hello() -> String {
            return "Aqua"
        }
        """
        let (codeKind, _) = ContentClassifier.classifyText(swiftSnippet, hasRTF: false)
        XCTAssertEqual(codeKind, .code)

        let (rtfKind, _) = ContentClassifier.classifyText("Hello formatted world", hasRTF: true)
        XCTAssertEqual(rtfKind, .richText)

        let (plainKind, _) = ContentClassifier.classifyText("Just a normal note", hasRTF: false)
        XCTAssertEqual(plainKind, .text)
    }

    func testPrivacyFilterBlocksConcealedAndPasswordManagers() {
        XCTAssertTrue(
            PrivacyFilter.shouldIgnore(
                pasteboardTypes: ["public.utf8-plain-text", "org.nspasteboard.ConcealedType"],
                sourceBundleID: "com.apple.Safari",
                ignoredBundleIDs: AppSettings.defaultIgnoredBundleIDs
            )
        )

        XCTAssertTrue(
            PrivacyFilter.shouldIgnore(
                pasteboardTypes: ["public.utf8-plain-text"],
                sourceBundleID: "com.1password.1password",
                ignoredBundleIDs: AppSettings.defaultIgnoredBundleIDs
            )
        )

        XCTAssertFalse(
            PrivacyFilter.shouldIgnore(
                pasteboardTypes: ["public.utf8-plain-text"],
                sourceBundleID: "com.apple.Terminal",
                ignoredBundleIDs: AppSettings.defaultIgnoredBundleIDs
            )
        )
    }

    func testEncryptedStorePersistenceDeduplicationAndRetention() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("iFanPasteTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let vaultURL = tmpDir.appendingPathComponent("vault.ifp")
        let store = EncryptedHistoryStore(vaultURL: vaultURL, keyProvider: InMemoryKeyProvider())

        let now = Date()
        let oldPinned = ClipboardItem(
            contentHash: ClipboardItem.sha256Hex(for: "pinned"),
            kind: .text,
            plainText: "Pinned API template",
            createdAt: now.addingTimeInterval(-90 * 86400),
            updatedAt: now.addingTimeInterval(-90 * 86400),
            isPinned: true
        )
        let expiredUnpinned = ClipboardItem(
            contentHash: ClipboardItem.sha256Hex(for: "expired"),
            kind: .text,
            plainText: "Old note",
            createdAt: now.addingTimeInterval(-45 * 86400),
            updatedAt: now.addingTimeInterval(-45 * 86400),
            isPinned: false
        )
        let recent = ClipboardItem(
            contentHash: ClipboardItem.sha256Hex(for: "recent"),
            kind: .text,
            plainText: "Fresh clip",
            createdAt: now,
            updatedAt: now,
            isPinned: false
        )

        var list = EncryptedHistoryStore.prune(
            [oldPinned, expiredUnpinned, recent],
            maxItems: 10,
            retentionDays: 30,
            now: now
        )
        XCTAssertEqual(list.count, 2)
        XCTAssertTrue(list.contains(where: { $0.id == oldPinned.id }))
        XCTAssertFalse(list.contains(where: { $0.id == expiredUnpinned.id }))

        // Upsert duplicate should promote instead of duplicating
        let dupRecent = ClipboardItem(
            contentHash: ClipboardItem.sha256Hex(for: "recent"),
            kind: .text,
            plainText: "Fresh clip",
            sourceAppName: "Xcode"
        )
        list = EncryptedHistoryStore.upsert(dupRecent, into: list, maxItems: 10, retentionDays: 30, now: now.addingTimeInterval(5))
        XCTAssertEqual(list.count, 2)
        XCTAssertEqual(list.first?.sourceAppName, "Xcode")

        // Round-trip encrypted save & load
        try store.saveItems(list)
        let rawOnDisk = try Data(contentsOf: vaultURL)
        XCTAssertNil(String(data: rawOnDisk, encoding: .utf8)?.range(of: "Fresh clip"))

        let loaded = try store.loadItems()
        XCTAssertEqual(loaded.count, 2)
        XCTAssertEqual(loaded.first?.plainText, "Fresh clip")
    }

    func testICloudDriveEncryptedSyncRoundTripAndMerge() async throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("iFanPasteSync-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let key = try CryptoVault.deriveSyncKey(passphrase: "shared-mac-pass", rounds: 10_000)
        let engine = ICloudDriveSyncEngine(folderURL: tmpDir)

        let itemA = ClipboardItem(
            contentHash: ClipboardItem.sha256Hex(for: "mac-a"),
            kind: .text,
            plainText: "Copied on MacBook Pro"
        )
        try await engine.push(items: [itemA], includeImages: false, key: key)

        let pulled = try await engine.pull(key: key)
        XCTAssertEqual(pulled.count, 1)
        XCTAssertEqual(pulled.first?.plainText, "Copied on MacBook Pro")

        let itemB = ClipboardItem(
            contentHash: ClipboardItem.sha256Hex(for: "mac-b"),
            kind: .link,
            plainText: "https://apple.com"
        )
        let merged = EncryptedHistoryStore.merge(local: [itemB], remote: pulled)
        XCTAssertEqual(merged.count, 2)
    }

    func testDeviceBoundSecretStoreRoundTrip() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("iFanPasteDeviceKey-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let keyStore = DeviceBoundSecretStore(filename: ".test-key.ifp", purpose: "test-key", directoryURL: tmpDir)
        let key1 = try keyStore.loadOrCreateKey()
        let key2 = try keyStore.loadOrCreateKey()
        XCTAssertEqual(key1.withUnsafeBytes { Data($0) }, key2.withUnsafeBytes { Data($0) })

        let passStore = DeviceBoundSecretStore(filename: ".test-pass.ifp", purpose: "test-pass", directoryURL: tmpDir)
        XCTAssertFalse(passStore.hasStoredSecret())
        try passStore.storeString("my-sync-passphrase")
        XCTAssertTrue(passStore.hasStoredSecret())
        XCTAssertEqual(passStore.loadString(), "my-sync-passphrase")

        let rawOnDisk = try Data(contentsOf: passStore.fileURL)
        XCTAssertNil(String(data: rawOnDisk, encoding: .utf8)?.range(of: "my-sync-passphrase"))

        passStore.deleteSecret()
        XCTAssertFalse(passStore.hasStoredSecret())
    }

    func testMultilineItemMetadataAndPreviewLines() {
        let multiline = ClipboardItem(
            contentHash: "multi",
            kind: .text,
            plainText: "Line one\nLine two\nLine three\nLine four\n"
        )
        XCTAssertTrue(multiline.isMultiline)
        XCTAssertEqual(multiline.lineCount, 4)
        XCTAssertEqual(multiline.previewLines, ["Line one", "Line two", "Line three"])

        let single = ClipboardItem(
            contentHash: "single",
            kind: .text,
            plainText: "Single line note\n"
        )
        XCTAssertFalse(single.isMultiline)
        XCTAssertEqual(single.lineCount, 1)
    }
}
