import AppKit
import Combine
import CryptoKit
import Foundation
import iFanPasteCore
import SwiftUI

enum HistoryFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case pinned = "Pinned"
    case text = "Text"
    case images = "Images"
    case links = "Links"
    case files = "Files"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .all: return "tray.full"
        case .pinned: return "pin.fill"
        case .text: return "doc.text"
        case .images: return "photo"
        case .links: return "link"
        case .files: return "folder"
        }
    }

    func matches(_ item: ClipboardItem) -> Bool {
        switch self {
        case .all: return true
        case .pinned: return item.isPinned
        case .text: return [.text, .richText, .code, .color].contains(item.kind)
        case .images: return item.kind == .image
        case .links: return item.kind == .link
        case .files: return item.kind == .file
        }
    }
}

@MainActor
final class AppState: ObservableObject {
    @Published var allItems: [ClipboardItem] = []
    @Published var searchText: String = ""
    @Published var activeFilter: HistoryFilter = .all
    @Published var selectedItemID: UUID?
    @Published var settings: AppSettings
    @Published var isPaused: Bool = false {
        didSet { monitor?.isPaused = isPaused }
    }
    @Published var isVaultLocked: Bool = false
    @Published var syncStatus: SyncStatus = .idle
    @Published var toastMessage: String?
    @Published var syncPassphraseConfigured: Bool = false
    @Published var detailPreviewItem: ClipboardItem?
    @Published private(set) var systemIsDark: Bool = false

    private let store: EncryptedHistoryStore
    private let syncPassphraseStore = AdaptiveKeyProvider(
        service: "com.ifanpaste.vault",
        account: "sync-passphrase",
        filename: ".sync-pass.ifp"
    )
    private var monitor: ClipboardMonitor?
    private let hotKeyManager = GlobalHotKeyManager()
    private var syncTimer: Timer?
    private var saveWorkItem: DispatchWorkItem?
    private var toastWorkItem: DispatchWorkItem?
    private var appearanceObservation: NSKeyValueObservation?
    private var themeNotificationObserver: NSObjectProtocol?

    var onToggleFloatingPanel: (() -> Void)?
    var onCloseActiveUI: ((Bool) -> Void)?
    var onOpenSettings: (() -> Void)?
    var onOpenAbout: (() -> Void)?
    var onAppearanceChanged: ((NSAppearance?) -> Void)?

    init(
        store: EncryptedHistoryStore = EncryptedHistoryStore(),
        startMonitoring: Bool = true
    ) {
        self.store = store
        let loadedSettings = startMonitoring ? SettingsStore.load() : .default
        self.settings = loadedSettings
        self.isVaultLocked = startMonitoring ? loadedSettings.requireAuthToUnlock : false
        // Never touch the sync passphrase store when sync is disabled!
        if !startMonitoring {
            self.syncPassphraseConfigured = true
        } else if loadedSettings.syncMode != .disabled {
            self.syncPassphraseConfigured = (syncPassphraseStore.loadString()?.isEmpty == false)
        } else {
            self.syncPassphraseConfigured = syncPassphraseStore.hasStoredStringWithoutPrompting()
        }

        if startMonitoring {
            loadVault()
            setupMonitor()
            applyAppearance()
            observeSystemAppearance()
            configureSyncTimer()
        }
    }

    var activeItems: [ClipboardItem] {
        allItems.filter { !$0.isDeleted }
    }

    var filteredItems: [ClipboardItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = activeItems.filter { item in
            guard activeFilter.matches(item) else { return false }
            guard !query.isEmpty else { return true }
            if let text = item.plainText, text.lowercased().contains(query) { return true }
            if let app = item.sourceAppName, app.lowercased().contains(query) { return true }
            if let hex = item.hexColor, hex.lowercased().contains(query) { return true }
            if item.fileURLs.contains(where: { $0.lowercased().contains(query) }) { return true }
            return item.kind.displayName.lowercased().contains(query)
        }
        return filtered.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned {
                return lhs.isPinned && !rhs.isPinned
            }
            return lhs.updatedAt > rhs.updatedAt
        }
    }

    var pinnedCount: Int {
        activeItems.filter { $0.isPinned }.count
    }

    func registerGlobalHotKey() {
        hotKeyManager.register(
            keyCode: settings.hotkeyKeyCode,
            modifiers: settings.hotkeyModifiers
        ) { [weak self] in
            self?.onToggleFloatingPanel?()
        }
    }

    func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        var copy = settings
        mutate(&copy)
        let appearanceChanged = copy.appearanceMode != settings.appearanceMode
        let hotkeyChanged = copy.hotkeyKeyCode != settings.hotkeyKeyCode || copy.hotkeyModifiers != settings.hotkeyModifiers
        let syncChanged = copy.syncMode != settings.syncMode || copy.customSyncFolderPath != settings.customSyncFolderPath

        settings = copy
        SettingsStore.save(copy)

        if appearanceChanged {
            applyAppearance()
        }
        if hotkeyChanged {
            registerGlobalHotKey()
        }
        if syncChanged {
            configureSyncTimer()
            if copy.syncMode != .disabled {
                Task { await performSync() }
            }
        }
    }

    var effectiveColorScheme: ColorScheme {
        switch settings.appearanceMode {
        case .system:
            return systemIsDark ? .dark : .light
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }

    /// Concrete NSAppearance for popovers and windows (always explicit so switching back to System
    /// overrides any previously pinned Light/Dark appearance on NSPopover and SwiftUI child popovers).
    var windowAppearance: NSAppearance? {
        NSAppearance(named: effectiveColorScheme == .dark ? .darkAqua : .aqua)
    }

    func applyAppearance() {
        switch settings.appearanceMode {
        case .system:
            // Reset NSApp.appearance to nil first so effectiveAppearance reflects true macOS System mode.
            NSApplication.shared.appearance = nil
            systemIsDark = Self.currentSystemIsDark()
        case .light:
            NSApplication.shared.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
        }
        onAppearanceChanged?(windowAppearance)
    }

    private static func currentSystemIsDark() -> Bool {
        NSApplication.shared.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }

    private func observeSystemAppearance() {
        appearanceObservation = NSApplication.shared.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                guard let self, self.settings.appearanceMode == .system else { return }
                let isDark = Self.currentSystemIsDark()
                if self.systemIsDark != isDark {
                    self.systemIsDark = isDark
                    self.onAppearanceChanged?(self.windowAppearance)
                }
            }
        }
        themeNotificationObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.settings.appearanceMode == .system else { return }
                NSApplication.shared.appearance = nil
                let isDark = Self.currentSystemIsDark()
                if self.systemIsDark != isDark {
                    self.systemIsDark = isDark
                }
                self.onAppearanceChanged?(self.windowAppearance)
            }
        }
    }

    func selectItem(_ item: ClipboardItem, plainTextOnly: Bool = false) {
        monitor?.writeToPasteboard(item, plainTextOnly: plainTextOnly)

        // Move selected item to top of recents
        if let idx = allItems.firstIndex(where: { $0.id == item.id }) {
            allItems[idx].updatedAt = Date()
            scheduleSave()
        }

        if plainTextOnly {
            showToast("Copied as Plain Text")
        } else {
            showToast("Copied to Clipboard")
        }

        onCloseActiveUI?(true)

        if settings.autoPasteOnSelect && ClipboardMonitor.hasAccessibilityPermission(prompt: false) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                ClipboardMonitor.simulateCommandV()
            }
        }
    }

    func togglePin(_ item: ClipboardItem) {
        guard let idx = allItems.firstIndex(where: { $0.id == item.id }) else { return }
        allItems[idx].isPinned.toggle()
        allItems[idx].updatedAt = Date()
        let pinned = allItems[idx].isPinned
        scheduleSave()
        showToast(pinned ? "Pinned to Vault" : "Unpinned")
    }

    func deleteItem(_ item: ClipboardItem) {
        guard let idx = allItems.firstIndex(where: { $0.id == item.id }) else { return }
        allItems[idx].isDeleted = true
        allItems[idx].updatedAt = Date()
        if detailPreviewItem?.id == item.id {
            detailPreviewItem = nil
        }
        if selectedItemID == item.id {
            selectedItemID = filteredItems.first?.id
        }
        scheduleSave()
        showToast("Removed from History")
    }

    func clearHistory(includePinned: Bool) {
        let now = Date()
        for idx in allItems.indices {
            if includePinned || !allItems[idx].isPinned {
                allItems[idx].isDeleted = true
                allItems[idx].updatedAt = now
            }
        }
        monitor?.cleanupExportedImages()
        detailPreviewItem = nil
        selectedItemID = nil
        scheduleSave()
        showToast(includePinned ? "Cleared Entire Vault" : "Cleared Unpinned History")
    }

    func cleanupTemporaryExports() {
        monitor?.cleanupExportedImages()
    }

    func moveSelection(delta: Int) {
        let list = filteredItems
        guard !list.isEmpty else {
            selectedItemID = nil
            return
        }
        guard let currentID = selectedItemID,
              let index = list.firstIndex(where: { $0.id == currentID }) else {
            selectedItemID = list.first?.id
            return
        }
        let next = max(0, min(list.count - 1, index + delta))
        selectedItemID = list[next].id
    }

    func pasteSelected(plainTextOnly: Bool = false) {
        let list = filteredItems
        let target = list.first(where: { $0.id == selectedItemID }) ?? list.first
        if let target {
            selectItem(target, plainTextOnly: plainTextOnly)
        }
    }

    func unlockVault() async {
        let ok = await BiometricAuthManager.authenticate(reason: "Unlock your encrypted iFanPaste clipboard vault")
        if ok {
            isVaultLocked = false
        }
    }

    func lockVaultIfEnabled() {
        if settings.requireAuthToUnlock {
            isVaultLocked = true
        }
    }

    func setSyncPassphrase(_ passphrase: String) {
        let trimmed = passphrase.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            syncPassphraseStore.deleteSecret()
            syncPassphraseConfigured = false
            showToast("Cleared Sync Passphrase")
        } else {
            do {
                try syncPassphraseStore.storeString(trimmed)
                syncPassphraseConfigured = true
                showToast("Saved E2EE Sync Passphrase")
            } catch {
                showToast("Error saving sync passphrase")
            }
        }
    }

    func performSync() async {
        guard settings.syncMode != .disabled else {
            syncStatus = .idle
            return
        }

        guard let passphrase = syncPassphraseStore.loadString(), !passphrase.isEmpty else {
            syncStatus = .unavailable("Set an E2EE Sync Passphrase in Settings first.")
            return
        }

        syncStatus = .syncing

        do {
            let syncKey = try CryptoVault.deriveSyncKey(passphrase: passphrase)
            let engine: ClipboardSyncEngine

            switch settings.syncMode {
            case .disabled:
                syncStatus = .idle
                return
            case .iCloudDrive:
                let folder = settings.customSyncFolderPath.map { URL(fileURLWithPath: $0, isDirectory: true) }
                guard ICloudDriveSyncEngine.isICloudDriveAvailable(folderURL: folder) else {
                    syncStatus = .unavailable("iCloud Drive folder not found. Sign into iCloud or choose a custom folder.")
                    return
                }
                engine = ICloudDriveSyncEngine(folderURL: folder)
            case .cloudKit:
                guard CloudKitEntitlementChecker.hasCloudKitEntitlement() else {
                    syncStatus = .unavailable("CloudKit needs Developer ID signing. Use iCloud Drive sync for unsigned builds.")
                    return
                }
                engine = CloudKitSyncEngine()
            }

            let remote = try await engine.pull(key: syncKey)
            let merged = EncryptedHistoryStore.merge(local: allItems, remote: remote)
            let pruned = EncryptedHistoryStore.prune(
                merged,
                maxItems: settings.maxHistoryItems,
                retentionDays: settings.retentionDays
            )
            allItems = pruned
            try store.saveItems(pruned)
            try await engine.push(items: pruned, includeImages: settings.syncIncludeImages, key: syncKey)
            syncStatus = .synced(Date())
        } catch {
            syncStatus = .error(error.localizedDescription)
        }
    }

    func showToast(_ message: String) {
        toastMessage = message
        toastWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.toastMessage = nil
        }
        toastWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0, execute: work)
    }

    private func loadVault() {
        do {
            allItems = try store.loadItems()
        } catch {
            allItems = []
        }
    }

    private func setupMonitor() {
        let monitor = ClipboardMonitor(
            settingsProvider: { [weak self] in self?.settings ?? .default },
            onCapture: { [weak self] item in
                self?.handleCapturedItem(item)
            }
        )
        self.monitor = monitor
        monitor.start()
    }

    private func handleCapturedItem(_ item: ClipboardItem) {
        allItems = EncryptedHistoryStore.upsert(
            item,
            into: allItems,
            maxItems: settings.maxHistoryItems,
            retentionDays: settings.retentionDays
        )
        if selectedItemID == nil {
            selectedItemID = filteredItems.first?.id
        }
        scheduleSave()
    }

    private func scheduleSave() {
        saveWorkItem?.cancel()
        let snapshot = allItems
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            try? self.store.saveItems(snapshot)
            if self.settings.syncMode != .disabled {
                Task { @MainActor in
                    await self.performSync()
                }
            }
        }
        saveWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    private func configureSyncTimer() {
        syncTimer?.invalidate()
        syncTimer = nil
        guard settings.syncMode != .disabled else { return }

        let timer = Timer(timeInterval: 90, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.performSync()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.syncTimer = timer
    }
}
