import CryptoKit
import Foundation

public struct VaultSnapshot: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var updatedAt: Date
    public var items: [ClipboardItem]

    public init(schemaVersion: Int = 1, updatedAt: Date = Date(), items: [ClipboardItem]) {
        self.schemaVersion = schemaVersion
        self.updatedAt = updatedAt
        self.items = items
    }
}

public final class EncryptedHistoryStore {
    public let vaultURL: URL
    private let keyProvider: VaultKeyProvider
    private let fileManager: FileManager
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private var cachedKey: SymmetricKey?

    public init(
        vaultURL: URL? = nil,
        keyProvider: VaultKeyProvider = AdaptiveKeyProvider(),
        fileManager: FileManager = .default
    ) {
        if let vaultURL {
            self.vaultURL = vaultURL
        } else {
            let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            let folder = appSupport.appendingPathComponent("iFanPaste", isDirectory: true)
            self.vaultURL = folder.appendingPathComponent("vault.ifp")
        }
        self.keyProvider = keyProvider
        self.fileManager = fileManager

        self.encoder = JSONEncoder()
        self.encoder.dateEncodingStrategy = .iso8601
        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601
    }

    private func resolvedKey() throws -> SymmetricKey {
        if let cachedKey {
            return cachedKey
        }
        let key = try keyProvider.loadOrCreateKey()
        cachedKey = key
        return key
    }

    public func loadItems() throws -> [ClipboardItem] {
        guard fileManager.fileExists(atPath: vaultURL.path) else {
            return []
        }
        let encrypted = try Data(contentsOf: vaultURL)
        let key = try resolvedKey()
        let plaintext = try CryptoVault.decrypt(encrypted, using: key)
        let snapshot = try decoder.decode(VaultSnapshot.self, from: plaintext)
        return snapshot.items
    }

    public func saveItems(_ items: [ClipboardItem]) throws {
        let dir = vaultURL.deletingLastPathComponent()
        if !fileManager.fileExists(atPath: dir.path) {
            try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
            try? fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dir.path)
        }
        let snapshot = VaultSnapshot(items: items)
        let plaintext = try encoder.encode(snapshot)
        let key = try resolvedKey()
        let encrypted = try CryptoVault.encrypt(plaintext, using: key)
        try encrypted.write(to: vaultURL, options: [.atomic])
        try? fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: vaultURL.path)
    }

    /// Inserts or promotes a newly captured item, deduplicating by contentHash, and applies retention rules.
    public static func upsert(
        _ newItem: ClipboardItem,
        into existing: [ClipboardItem],
        maxItems: Int,
        retentionDays: Int,
        now: Date = Date()
    ) -> [ClipboardItem] {
        var result = existing

        if let index = result.firstIndex(where: { !$0.isDeleted && $0.contentHash == newItem.contentHash }) {
            var existingItem = result.remove(at: index)
            existingItem.updatedAt = now
            existingItem.createdAt = now
            existingItem.sourceAppName = newItem.sourceAppName ?? existingItem.sourceAppName
            existingItem.sourceAppBundleID = newItem.sourceAppBundleID ?? existingItem.sourceAppBundleID
            result.insert(existingItem, at: 0)
        } else {
            result.insert(newItem, at: 0)
        }

        return prune(result, maxItems: maxItems, retentionDays: retentionDays, now: now)
    }

    /// Applies age-based retention and maximum unpinned count while preserving pinned items and recent tombstones.
    public static func prune(
        _ items: [ClipboardItem],
        maxItems: Int,
        retentionDays: Int,
        now: Date = Date()
    ) -> [ClipboardItem] {
        let active = items.filter { !$0.isDeleted }
        let tombstones = items.filter { $0.isDeleted && now.timeIntervalSince($0.updatedAt) < 30 * 86400 }

        let pinned = active.filter { $0.isPinned }.sorted { $0.updatedAt > $1.updatedAt }
        var unpinned = active.filter { !$0.isPinned }.sorted { $0.updatedAt > $1.updatedAt }

        if retentionDays > 0 {
            let cutoff = now.addingTimeInterval(-Double(retentionDays) * 86400)
            unpinned = unpinned.filter { $0.updatedAt >= cutoff }
        }

        let limit = max(1, maxItems)
        if unpinned.count > limit {
            unpinned = Array(unpinned.prefix(limit))
        }

        let combined = (pinned + unpinned).sorted { $0.updatedAt > $1.updatedAt }
        return combined + tombstones
    }

    /// Last-write-wins merge for conflict-free sync across devices.
    public static func merge(local: [ClipboardItem], remote: [ClipboardItem]) -> [ClipboardItem] {
        var byID: [UUID: ClipboardItem] = [:]
        for item in local {
            byID[item.id] = item
        }
        for remoteItem in remote {
            if let localItem = byID[remoteItem.id] {
                if remoteItem.updatedAt > localItem.updatedAt {
                    byID[remoteItem.id] = remoteItem
                }
            } else if !remoteItem.isDeleted {
                // Deduplicate identical active content across different UUIDs
                if let dupKey = byID.first(where: { !$0.value.isDeleted && $0.value.contentHash == remoteItem.contentHash })?.key,
                   let dup = byID[dupKey] {
                    var winner = remoteItem.updatedAt > dup.updatedAt ? remoteItem : dup
                    winner.isPinned = dup.isPinned || remoteItem.isPinned
                    byID[dupKey] = winner
                } else {
                    byID[remoteItem.id] = remoteItem
                }
            } else {
                byID[remoteItem.id] = remoteItem
            }
        }
        return Array(byID.values).sorted { $0.updatedAt > $1.updatedAt }
    }
}
