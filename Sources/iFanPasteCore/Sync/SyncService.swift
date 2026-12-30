import CloudKit
import CryptoKit
import Foundation
import Security

public enum SyncStatus: Equatable, Sendable {
    case idle
    case syncing
    case synced(Date)
    case unavailable(String)
    case error(String)

    public var label: String {
        switch self {
        case .idle:
            return "Ready"
        case .syncing:
            return "Syncing…"
        case .synced(let date):
            let formatter = RelativeDateTimeFormatter()
            formatter.unitsStyle = .short
            return "Synced \(formatter.localizedString(for: date, relativeTo: Date()))"
        case .unavailable(let reason):
            return reason
        case .error(let message):
            return "Sync Error: \(message)"
        }
    }
}

public protocol ClipboardSyncEngine: Sendable {
    func push(items: [ClipboardItem], includeImages: Bool, key: SymmetricKey) async throws
    func pull(key: SymmetricKey) async throws -> [ClipboardItem]
}

// MARK: - iCloud Drive Encrypted Vault Sync (Works with or without Developer ID signing!)

public final class ICloudDriveSyncEngine: ClipboardSyncEngine, @unchecked Sendable {
    public let syncFileURL: URL
    private let fileManager: FileManager
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public static var defaultICloudDriveFolder: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs/iFanPaste", isDirectory: true)
    }

    public init(folderURL: URL? = nil, fileManager: FileManager = .default) {
        let folder = folderURL ?? Self.defaultICloudDriveFolder
        self.syncFileURL = folder.appendingPathComponent("sync-vault.ifp")
        self.fileManager = fileManager
        self.encoder = JSONEncoder()
        self.encoder.dateEncodingStrategy = .iso8601
        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601
    }

    public static func isICloudDriveAvailable(folderURL: URL? = nil) -> Bool {
        let target = folderURL ?? defaultICloudDriveFolder
        let cloudDocsRoot = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs", isDirectory: true)
        if target.path.hasPrefix(cloudDocsRoot.path) {
            return FileManager.default.fileExists(atPath: cloudDocsRoot.path)
        }
        return true
    }

    public func push(items: [ClipboardItem], includeImages: Bool, key: SymmetricKey) async throws {
        let folder = syncFileURL.deletingLastPathComponent()
        if !fileManager.fileExists(atPath: folder.path) {
            try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        }

        let filtered = items.map { item -> ClipboardItem in
            guard !includeImages && item.kind == .image else { return item }
            var stripped = item
            stripped.imageData = nil
            return stripped
        }.filter { includeImages || $0.kind != .image }

        let snapshot = VaultSnapshot(items: filtered)
        let plaintext = try encoder.encode(snapshot)
        let encrypted = try CryptoVault.encrypt(plaintext, using: key)

        var coordinatorError: NSError?
        var writeError: Error?
        var wroteViaCoordinator = false
        let coordinator = NSFileCoordinator(filePresenter: nil)
        coordinator.coordinate(writingItemAt: syncFileURL, options: .forReplacing, error: &coordinatorError) { url in
            do {
                try encrypted.write(to: url, options: [.atomic])
                wroteViaCoordinator = true
            } catch {
                writeError = error
            }
        }
        if let writeError { throw writeError }
        if !wroteViaCoordinator {
            // Fallback to direct atomic write when filecoordinationd is unavailable (e.g. headless CI/sandbox)
            try encrypted.write(to: syncFileURL, options: [.atomic])
        }
    }

    public func pull(key: SymmetricKey) async throws -> [ClipboardItem] {
        guard fileManager.fileExists(atPath: syncFileURL.path) else {
            return []
        }

        var coordinatorError: NSError?
        var readError: Error?
        var encryptedData: Data?

        let coordinator = NSFileCoordinator(filePresenter: nil)
        coordinator.coordinate(readingItemAt: syncFileURL, options: [], error: &coordinatorError) { url in
            do {
                encryptedData = try Data(contentsOf: url)
            } catch {
                readError = error
            }
        }
        if let readError { throw readError }
        if encryptedData == nil {
            encryptedData = try Data(contentsOf: syncFileURL)
        }
        guard let encrypted = encryptedData else { return [] }

        let plaintext = try CryptoVault.decrypt(encrypted, using: key)
        let snapshot = try decoder.decode(VaultSnapshot.self, from: plaintext)
        return snapshot.items
    }
}

// MARK: - CloudKit Private Database E2EE Sync (Activated when signed with iCloud entitlements)

public enum CloudKitEntitlementChecker {
    public static let containerIdentifier = "iCloud.com.ifanpaste.app"

    public static func hasCloudKitEntitlement() -> Bool {
        var selfCode: SecCode?
        guard SecCodeCopySelf(SecCSFlags(), &selfCode) == errSecSuccess,
              let code = selfCode else {
            return false
        }
        var staticCode: SecStaticCode?
        guard SecCodeCopyStaticCode(code, SecCSFlags(), &staticCode) == errSecSuccess,
              let staticRef = staticCode else {
            return false
        }
        var infoCF: CFDictionary?
        guard SecCodeCopySigningInformation(
            staticRef,
            SecCSFlags(rawValue: kSecCSSigningInformation),
            &infoCF
        ) == errSecSuccess,
        let info = infoCF as? [String: Any],
        let entitlements = info[kSecCodeInfoEntitlementsDict as String] as? [String: Any],
        let containers = entitlements["com.apple.developer.icloud-container-identifiers"] as? [String] else {
            return false
        }
        return containers.contains(containerIdentifier) || !containers.isEmpty
    }
}

public enum CloudKitSyncError: Error, LocalizedError {
    case missingEntitlement

    public var errorDescription: String? {
        switch self {
        case .missingEntitlement:
            return "CloudKit requires signing with an Apple Developer ID and iCloud entitlements. Switch to iCloud Drive sync for unsigned builds."
        }
    }
}

public final class CloudKitSyncEngine: ClipboardSyncEngine, @unchecked Sendable {
    private let containerID: String
    private let recordType = "EncryptedClip"
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(containerID: String = CloudKitEntitlementChecker.containerIdentifier) {
        self.containerID = containerID
        self.encoder = JSONEncoder()
        self.encoder.dateEncodingStrategy = .iso8601
        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601
    }

    public func push(items: [ClipboardItem], includeImages: Bool, key: SymmetricKey) async throws {
        guard CloudKitEntitlementChecker.hasCloudKitEntitlement() else {
            throw CloudKitSyncError.missingEntitlement
        }

        let db = CKContainer(identifier: containerID).privateCloudDatabase
        let syncable = items.filter { includeImages || $0.kind != .image }.prefix(100)

        var records: [CKRecord] = []
        for item in syncable {
            let recordID = CKRecord.ID(recordName: item.id.uuidString)
            let record = CKRecord(recordType: recordType, recordID: recordID)
            let plain = try encoder.encode(item)
            let encrypted = try CryptoVault.encrypt(plain, using: key)
            record["encryptedPayload"] = encrypted as CKRecordValue
            record["updatedAt"] = item.updatedAt as CKRecordValue
            record["isDeleted"] = (item.isDeleted ? 1 : 0) as CKRecordValue
            records.append(record)
        }

        guard !records.isEmpty else { return }
        _ = try await db.modifyRecords(saving: records, deleting: [], savePolicy: .changedKeys)
    }

    public func pull(key: SymmetricKey) async throws -> [ClipboardItem] {
        guard CloudKitEntitlementChecker.hasCloudKitEntitlement() else {
            throw CloudKitSyncError.missingEntitlement
        }

        let db = CKContainer(identifier: containerID).privateCloudDatabase
        let query = CKQuery(recordType: recordType, predicate: NSPredicate(value: true))
        query.sortDescriptors = [NSSortDescriptor(key: "updatedAt", ascending: false)]

        let (results, _) = try await db.records(matching: query, resultsLimit: 150)
        var items: [ClipboardItem] = []

        for (_, result) in results {
            guard case .success(let record) = result,
                  let encrypted = record["encryptedPayload"] as? Data else {
                continue
            }
            if let plain = try? CryptoVault.decrypt(encrypted, using: key),
               let item = try? decoder.decode(ClipboardItem.self, from: plain) {
                items.append(item)
            }
        }
        return items
    }
}
