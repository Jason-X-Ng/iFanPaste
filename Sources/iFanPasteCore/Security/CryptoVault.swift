import CommonCrypto
import CryptoKit
import Foundation
import IOKit
import Security

public enum CryptoVaultError: Error, LocalizedError {
    case invalidEnvelope
    case keyDerivationFailed
    case keychainError(OSStatus)
    case decryptionFailed

    public var errorDescription: String? {
        switch self {
        case .invalidEnvelope:
            return "Encrypted vault header is invalid or corrupted."
        case .keyDerivationFailed:
            return "Failed to derive encryption key from passphrase."
        case .keychainError(let status):
            return "Keychain operation failed with status \(status)."
        case .decryptionFailed:
            return "Failed to decrypt data. The encryption key or sync passphrase may not match."
        }
    }
}

public enum CodeSigningInspector {
    /// Returns true only when the running app is signed with a real Apple Developer Team ID.
    /// Ad-hoc signed builds have no stable Team ID, which causes macOS's legacy login Keychain
    /// to repeatedly prompt the user for their password.
    public static func hasAppleDeveloperTeamID() -> Bool {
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
        let teamID = info[kSecCodeInfoTeamIdentifier as String] as? String else {
            return false
        }
        return !teamID.isEmpty
    }
}

public protocol VaultKeyProvider: Sendable {
    func loadOrCreateKey() throws -> SymmetricKey
}

public struct InMemoryKeyProvider: VaultKeyProvider {
    private let keyData: Data

    public init(key: SymmetricKey = SymmetricKey(size: .bits256)) {
        self.keyData = key.withUnsafeBytes { Data($0) }
    }

    public func loadOrCreateKey() throws -> SymmetricKey {
        SymmetricKey(data: keyData)
    }
}

/// Hardware-bound 0600 key storage for ad-hoc signed / open-source builds.
/// Protects a random 256-bit AES key (or sync passphrase) using a wrapping key derived
/// from this Mac's IOPlatformUUID + POSIX UID via HKDF-SHA256, avoiding macOS Keychain
/// password nag dialogs while keeping the vault encrypted at rest and tied to this Mac.
public final class DeviceBoundSecretStore: VaultKeyProvider, @unchecked Sendable {
    public let fileURL: URL
    private let purpose: String
    private let fileManager: FileManager

    public init(
        filename: String = ".vault-key.ifp",
        purpose: String = "local-master-key",
        directoryURL: URL? = nil,
        fileManager: FileManager = .default
    ) {
        let dir: URL
        if let directoryURL {
            dir = directoryURL
        } else {
            let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            dir = appSupport.appendingPathComponent("iFanPaste", isDirectory: true)
        }
        self.fileURL = dir.appendingPathComponent(filename)
        self.purpose = purpose
        self.fileManager = fileManager
    }

    public func loadOrCreateKey() throws -> SymmetricKey {
        if let existing = try loadRawData(), existing.count == 32 {
            return SymmetricKey(data: existing)
        }
        let fresh = SymmetricKey(size: .bits256)
        let raw = fresh.withUnsafeBytes { Data($0) }
        try storeRawData(raw)
        return fresh
    }

    public func hasStoredSecret() -> Bool {
        fileManager.fileExists(atPath: fileURL.path)
    }

    public func loadString() -> String? {
        guard let data = try? loadRawData() else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public func storeString(_ value: String) throws {
        try storeRawData(Data(value.utf8))
    }

    public func deleteSecret() {
        try? fileManager.removeItem(at: fileURL)
    }

    private func loadRawData() throws -> Data? {
        guard fileManager.fileExists(atPath: fileURL.path) else {
            return nil
        }
        let wrapped = try Data(contentsOf: fileURL)
        return try CryptoVault.decrypt(wrapped, using: deviceWrappingKey())
    }

    private func storeRawData(_ data: Data) throws {
        let dir = fileURL.deletingLastPathComponent()
        if !fileManager.fileExists(atPath: dir.path) {
            try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
            try? fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dir.path)
        }
        let wrapped = try CryptoVault.encrypt(data, using: deviceWrappingKey())
        try wrapped.write(to: fileURL, options: [.atomic])
        try? fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
    }

    private func deviceWrappingKey() -> SymmetricKey {
        let uuid = Self.hardwarePlatformUUID() ?? "fallback-host-identifier"
        let uid = getuid()
        let ikm = SymmetricKey(data: Data("\(uuid):\(uid):com.ifanpaste.device-wrap".utf8))
        return HKDF<SHA256>.deriveKey(
            inputKeyMaterial: ikm,
            salt: Data("com.ifanpaste.hkdf.v1".utf8),
            info: Data(purpose.utf8),
            outputByteCount: 32
        )
    }

    private static func hardwarePlatformUUID() -> String? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPlatformExpertDevice"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        guard let cfValue = IORegistryEntryCreateCFProperty(
            service,
            "IOPlatformUUID" as CFString,
            kCFAllocatorDefault,
            0
        )?.takeRetainedValue() else {
            return nil
        }
        return cfValue as? String
    }
}

public struct KeychainKeyProvider: VaultKeyProvider {
    public let service: String
    public let account: String

    public init(service: String = "com.ifanpaste.vault", account: String = "local-master-key") {
        self.service = service
        self.account = account
    }

    public func loadOrCreateKey() throws -> SymmetricKey {
        if let existing = try loadKey() {
            return existing
        }
        let fresh = SymmetricKey(size: .bits256)
        let raw = fresh.withUnsafeBytes { Data($0) }
        try storeKeyData(raw)
        return fresh
    }

    public func loadKey() throws -> SymmetricKey? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess, let data = result as? Data, data.count == 32 else {
            throw CryptoVaultError.keychainError(status)
        }
        return SymmetricKey(data: data)
    }

    public func storeKeyData(_ data: Data) throws {
        let deleteQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(deleteQuery as CFDictionary)

        let addQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let status = SecItemAdd(addQuery as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw CryptoVaultError.keychainError(status)
        }
    }

    public func storeString(_ value: String) throws {
        try storeKeyData(Data(value.utf8))
    }

    public func loadString() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    public func deleteKey() {
        let deleteQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(deleteQuery as CFDictionary)
    }
}

/// Automatically uses macOS Keychain on Apple Developer signed builds, and DeviceBoundSecretStore
/// on ad-hoc signed builds (preventing repetitive macOS login Keychain password prompts).
/// Caches loaded secrets in memory so clipboard saves never re-query Keychain or disk.
public final class AdaptiveKeyProvider: VaultKeyProvider, @unchecked Sendable {
    public static var usesKeychain: Bool {
        CodeSigningInspector.hasAppleDeveloperTeamID()
    }

    public static var storageLabel: String {
        usesKeychain ? "Keychain AES-256" : "Device-Bound AES-256"
    }

    private let keychain: KeychainKeyProvider
    private let deviceStore: DeviceBoundSecretStore
    private let lock = NSLock()
    private var cachedKey: SymmetricKey?
    private var cachedString: String?
    private var didLoadString = false

    public init(
        service: String = "com.ifanpaste.vault",
        account: String = "local-master-key",
        filename: String = ".vault-key.ifp"
    ) {
        self.keychain = KeychainKeyProvider(service: service, account: account)
        self.deviceStore = DeviceBoundSecretStore(filename: filename, purpose: account)
    }

    public func loadOrCreateKey() throws -> SymmetricKey {
        lock.lock()
        defer { lock.unlock() }
        if let cachedKey {
            return cachedKey
        }
        let key: SymmetricKey
        if Self.usesKeychain {
            key = try keychain.loadOrCreateKey()
        } else {
            key = try deviceStore.loadOrCreateKey()
        }
        cachedKey = key
        return key
    }

    public func hasStoredStringWithoutPrompting() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if didLoadString {
            return cachedString?.isEmpty == false
        }
        if Self.usesKeychain {
            return false
        }
        return deviceStore.hasStoredSecret()
    }

    public func loadString() -> String? {
        lock.lock()
        defer { lock.unlock() }
        if didLoadString {
            return cachedString
        }
        let value = Self.usesKeychain ? keychain.loadString() : deviceStore.loadString()
        cachedString = value
        didLoadString = true
        return value
    }

    public func storeString(_ value: String) throws {
        lock.lock()
        defer { lock.unlock() }
        if Self.usesKeychain {
            try keychain.storeString(value)
        } else {
            try deviceStore.storeString(value)
        }
        cachedString = value
        didLoadString = true
    }

    public func deleteSecret() {
        lock.lock()
        defer { lock.unlock() }
        if Self.usesKeychain {
            keychain.deleteKey()
        } else {
            deviceStore.deleteSecret()
        }
        cachedString = nil
        didLoadString = true
    }
}

public enum CryptoVault {
    private static let magicHeader = Data("IFP1".utf8)
    public static let defaultSyncSalt = Data("com.ifanpaste.e2ee.sync.v1".utf8)

    public static func encrypt(_ plaintext: Data, using key: SymmetricKey) throws -> Data {
        let sealed = try AES.GCM.seal(plaintext, using: key)
        guard let combined = sealed.combined else {
            throw CryptoVaultError.invalidEnvelope
        }
        var envelope = Data(capacity: magicHeader.count + combined.count)
        envelope.append(magicHeader)
        envelope.append(combined)
        return envelope
    }

    public static func decrypt(_ envelope: Data, using key: SymmetricKey) throws -> Data {
        guard envelope.count > magicHeader.count,
              envelope.prefix(magicHeader.count) == magicHeader else {
            throw CryptoVaultError.invalidEnvelope
        }
        let payload = envelope.dropFirst(magicHeader.count)
        do {
            let box = try AES.GCM.SealedBox(combined: payload)
            return try AES.GCM.open(box, using: key)
        } catch {
            throw CryptoVaultError.decryptionFailed
        }
    }

    /// Derives a deterministic 256-bit key from a user passphrase using PBKDF2-HMAC-SHA256
    /// so multiple Macs can decrypt the same E2EE iCloud vault without transmitting the key.
    public static func deriveSyncKey(passphrase: String, salt: Data = defaultSyncSalt, rounds: UInt32 = 200_000) throws -> SymmetricKey {
        let passwordData = Data(passphrase.utf8)
        var derivedBytes = [UInt8](repeating: 0, count: 32)
        let status = derivedBytes.withUnsafeMutableBytes { derivedPtr in
            passwordData.withUnsafeBytes { passwordPtr in
                salt.withUnsafeBytes { saltPtr in
                    CCKeyDerivationPBKDF(
                        CCPBKDFAlgorithm(kCCPBKDF2),
                        passwordPtr.bindMemory(to: Int8.self).baseAddress,
                        passwordData.count,
                        saltPtr.bindMemory(to: UInt8.self).baseAddress,
                        salt.count,
                        CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                        rounds,
                        derivedPtr.bindMemory(to: UInt8.self).baseAddress,
                        32
                    )
                }
            }
        }
        guard status == kCCSuccess else {
            throw CryptoVaultError.keyDerivationFailed
        }
        return SymmetricKey(data: Data(derivedBytes))
    }
}
