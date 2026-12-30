import Foundation

public enum AquaAppearanceMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

public enum AquaGelTint: String, Codable, CaseIterable, Identifiable, Sendable {
    case graphite
    case jade
    case amber
    case rose
    case amethyst
    case cobalt

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .graphite: return "Graphite"
        case .jade: return "Jade"
        case .amber: return "Amber"
        case .rose: return "Coral Rose"
        case .amethyst: return "Amethyst"
        case .cobalt: return "Classic Aqua"
        }
    }
}

public enum SyncBackendMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case disabled
    case iCloudDrive
    case cloudKit

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .disabled: return "Off (Local Vault Only)"
        case .iCloudDrive: return "iCloud Drive (Encrypted Vault)"
        case .cloudKit: return "iCloud CloudKit (Private DB)"
        }
    }
}

public struct AppSettings: Codable, Equatable, Sendable {
    public var appearanceMode: AquaAppearanceMode
    public var gelTint: AquaGelTint
    public var showPinstripes: Bool
    public var maxHistoryItems: Int
    public var retentionDays: Int
    public var captureImages: Bool
    public var maxImageSizeMB: Int
    public var autoPasteOnSelect: Bool
    public var requireAuthToUnlock: Bool
    public var ignoredBundleIDs: [String]
    public var syncMode: SyncBackendMode
    public var syncIncludeImages: Bool
    public var customSyncFolderPath: String?
    public var hotkeyKeyCode: UInt32
    public var hotkeyModifiers: UInt32

    public static let defaultIgnoredBundleIDs: [String] = [
        "com.apple.keychainaccess",
        "com.apple.Passwords",
        "com.agilebits.onepassword7",
        "com.1password.1password",
        "com.bitwarden.desktop",
        "org.keepassxc.keepassxc",
        "com.dashlane.Dashlane",
        "com.lastpass.LastPass",
        "in.sinew.Enpass-Desktop"
    ]

    public static let `default` = AppSettings(
        appearanceMode: .system,
        gelTint: .graphite,
        showPinstripes: true,
        maxHistoryItems: 250,
        retentionDays: 30,
        captureImages: true,
        maxImageSizeMB: 8,
        autoPasteOnSelect: false,
        requireAuthToUnlock: false,
        ignoredBundleIDs: defaultIgnoredBundleIDs,
        syncMode: .disabled,
        syncIncludeImages: false,
        customSyncFolderPath: nil,
        hotkeyKeyCode: 9, // 'V'
        hotkeyModifiers: 0x0100 | 0x0200 // cmdKey | shiftKey
    )

    public init(
        appearanceMode: AquaAppearanceMode = .system,
        gelTint: AquaGelTint = .graphite,
        showPinstripes: Bool = true,
        maxHistoryItems: Int = 250,
        retentionDays: Int = 30,
        captureImages: Bool = true,
        maxImageSizeMB: Int = 8,
        autoPasteOnSelect: Bool = false,
        requireAuthToUnlock: Bool = false,
        ignoredBundleIDs: [String] = AppSettings.defaultIgnoredBundleIDs,
        syncMode: SyncBackendMode = .disabled,
        syncIncludeImages: Bool = false,
        customSyncFolderPath: String? = nil,
        hotkeyKeyCode: UInt32 = 9,
        hotkeyModifiers: UInt32 = 0x0100 | 0x0200
    ) {
        self.appearanceMode = appearanceMode
        self.gelTint = gelTint
        self.showPinstripes = showPinstripes
        self.maxHistoryItems = maxHistoryItems
        self.retentionDays = retentionDays
        self.captureImages = captureImages
        self.maxImageSizeMB = maxImageSizeMB
        self.autoPasteOnSelect = autoPasteOnSelect
        self.requireAuthToUnlock = requireAuthToUnlock
        self.ignoredBundleIDs = ignoredBundleIDs
        self.syncMode = syncMode
        self.syncIncludeImages = syncIncludeImages
        self.customSyncFolderPath = customSyncFolderPath
        self.hotkeyKeyCode = hotkeyKeyCode
        self.hotkeyModifiers = hotkeyModifiers
    }
}

public enum SettingsStore {
    private static let key = "com.ifanpaste.settings.v1"

    public static func load(from defaults: UserDefaults = .standard) -> AppSettings {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) else {
            return .default
        }
        return decoded
    }

    public static func save(_ settings: AppSettings, to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: key)
        }
    }
}
