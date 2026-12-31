import AppKit
import iFanPasteCore
import SwiftUI

enum PreferencesTab: String, CaseIterable, Identifiable {
    case general = "General"
    case appearance = "Aqua Theme"
    case security = "Security"
    case sync = "iCloud Sync"
    case shortcuts = "Shortcuts"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .general: return "gearshape.fill"
        case .appearance: return "drop.fill"
        case .security: return "lock.shield.fill"
        case .sync: return "icloud.fill"
        case .shortcuts: return "command"
        }
    }
}

struct SettingsView: View {
    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @State private var activeTab: PreferencesTab
    @State private var launchAtLogin = LaunchAtLoginManager.isEnabled
    @State private var launchError: String?
    @State private var newBundleID: String = ""
    @State private var passphraseInput: String = ""
    @State private var previewSwitch: Bool = true
    @State private var previewSearch: String = "Aqua Design"

    init(appState: AppState, initialTab: PreferencesTab = .appearance) {
        self.appState = appState
        self._activeTab = State(initialValue: initialTab)
    }

    private var effectiveColorScheme: ColorScheme {
        appState.resolvedColorScheme(system: colorScheme)
    }

    private var palette: AquaPalette {
        AquaPalette(tint: appState.settings.gelTint, colorScheme: effectiveColorScheme)
    }

    var body: some View {
        ZStack {
            AquaPinstripeBackground(
                palette: palette,
                showPinstripes: appState.settings.showPinstripes
            )

            VStack(spacing: 0) {
                classicAquaToolbar

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        switch activeTab {
                        case .general:
                            generalTab
                        case .appearance:
                            appearanceTab
                        case .security:
                            securityTab
                        case .sync:
                            syncTab
                        case .shortcuts:
                            shortcutsTab
                        }
                    }
                    .padding(18)
                }
            }
        }
        .frame(width: 600, height: 510)
        .preferredColorScheme(appState.preferredColorScheme)
    }

    // MARK: - Classic Mac OS X Preferences Toolbar

    private var classicAquaToolbar: some View {
        AquaChromeBar(palette: palette, edge: .top) {
            HStack(spacing: 6) {
                ForEach(PreferencesTab.allCases) { tab in
                    let selected = activeTab == tab
                    Button {
                        withAnimation(.easeInOut(duration: 0.14)) {
                            activeTab = tab
                        }
                    } label: {
                        VStack(spacing: 4) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(
                                        selected
                                            ? LinearGradient(
                                                colors: [palette.gelTop, palette.gelMid, palette.gelBottom],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                            : LinearGradient(
                                                colors: [palette.neutralTop, palette.neutralMid],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                    )
                                    .frame(width: 34, height: 28)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(selected ? palette.gelBorder : palette.neutralBorder, lineWidth: 0.8)
                                    )
                                    .shadow(color: selected ? palette.gelGlow : .clear, radius: 2.5, y: 1)

                                Image(systemName: tab.symbolName)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundColor(selected ? .white : palette.secondaryText)
                            }

                            Text(tab.rawValue)
                                .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                                .foregroundColor(selected ? palette.primaryText : palette.secondaryText)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(selected ? Color.black.opacity(palette.isDark ? 0.24 : 0.06) : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
    }

    // MARK: - Appearance Tab (Aqua Light/Dark + Gel Tints)

    private var appearanceTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            AquaWell(palette: palette) {
                VStack(alignment: .leading, spacing: 12) {
                    sectionHeader("Theme Mode", subtitle: "Combine classic Mac OS X Aqua geometry with modern Light and Dark themes.")

                    AquaSegmentedControl(
                        options: AquaAppearanceMode.allCases,
                        selection: Binding(
                            get: { appState.settings.appearanceMode },
                            set: { mode in appState.updateSettings { $0.appearanceMode = mode } }
                        ),
                        palette: palette,
                        compact: false,
                        label: { $0.displayName }
                    )

                    AquaEtchedDivider(palette: palette)

                    sectionHeader("Aqua Gel Tint", subtitle: "Choose a signature translucent gel tint beyond classic blue.")

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                        ForEach(AquaGelTint.allCases) { tint in
                            let selected = appState.settings.gelTint == tint
                            Button {
                                appState.updateSettings { $0.gelTint = tint }
                            } label: {
                                HStack(spacing: 10) {
                                    AquaGemSwatch(
                                        tint: tint,
                                        isSelected: selected,
                                        colorScheme: effectiveColorScheme,
                                        size: 24
                                    )
                                    Text(tint.displayName)
                                        .font(.system(size: 12, weight: selected ? .semibold : .medium))
                                        .foregroundColor(palette.primaryText)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(selected ? palette.cardSelectedTint : palette.cardBackground)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .strokeBorder(selected ? palette.accentSolid : palette.cardBorder, lineWidth: selected ? 1.1 : 0.75)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    AquaEtchedDivider(palette: palette)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Classic Aqua Pinstripes")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(palette.primaryText)
                            Text("Subtle horizontal OS X pinstripe texture across Light & Dark backgrounds.")
                                .font(.system(size: 11))
                                .foregroundColor(palette.secondaryText)
                        }
                        Spacer()
                        AquaToggle(
                            isOn: Binding(
                                get: { appState.settings.showPinstripes },
                                set: { v in appState.updateSettings { $0.showPinstripes = v } }
                            ),
                            palette: palette
                        )
                    }
                }
            }

            // Live Interactive Aqua Preview
            AquaWell(palette: palette) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Live Aqua Controls Preview")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(palette.primaryText)

                    HStack(spacing: 10) {
                        Button("Primary Gel") {}
                            .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .gel))
                        Button("Pearl Glass") {}
                            .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .neutral))
                        AquaToggle(isOn: $previewSwitch, palette: palette)
                        AquaSearchField(text: $previewSearch, palette: palette)
                    }
                }
            }
        }
    }

    // MARK: - General Tab

    private var generalTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            AquaWell(palette: palette) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Launch iFanPaste at Login")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(palette.primaryText)
                            Text("Start quietly in the macOS menu bar whenever you sign in.")
                                .font(.system(size: 11))
                                .foregroundColor(palette.secondaryText)
                        }
                        Spacer()
                        AquaToggle(
                            isOn: Binding(
                                get: { launchAtLogin },
                                set: { newValue in
                                    launchError = LaunchAtLoginManager.setEnabled(newValue)
                                    launchAtLogin = LaunchAtLoginManager.isEnabled
                                }
                            ),
                            palette: palette
                        )
                    }

                    if let launchError {
                        Text("Note: \(launchError) (Install iFanPaste.app into /Applications to register login items.)")
                            .font(.system(size: 10.5))
                            .foregroundColor(.orange)
                    }

                    AquaEtchedDivider(palette: palette)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Maximum History Items")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(palette.primaryText)
                            Text("Pinned clips are always preserved beyond this limit.")
                                .font(.system(size: 11))
                                .foregroundColor(palette.secondaryText)
                        }
                        Spacer()
                        Picker("", selection: Binding(
                            get: { appState.settings.maxHistoryItems },
                            set: { v in appState.updateSettings { $0.maxHistoryItems = v } }
                        )) {
                            ForEach([50, 100, 250, 500, 1000], id: \.self) { count in
                                Text("\(count) clips").tag(count)
                            }
                        }
                        .frame(width: 125)
                    }

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Auto-Expire Unpinned Clips")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(palette.primaryText)
                            Text("Automatically purge older unpinned items from the encrypted vault.")
                                .font(.system(size: 11))
                                .foregroundColor(palette.secondaryText)
                        }
                        Spacer()
                        Picker("", selection: Binding(
                            get: { appState.settings.retentionDays },
                            set: { v in appState.updateSettings { $0.retentionDays = v } }
                        )) {
                            Text("7 Days").tag(7)
                            Text("30 Days").tag(30)
                            Text("90 Days").tag(90)
                            Text("Never").tag(0)
                        }
                        .frame(width: 125)
                    }

                    AquaEtchedDivider(palette: palette)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Capture Images & Screenshots")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(palette.primaryText)
                            Text("Store copied PNG/TIFF images (up to \(appState.settings.maxImageSizeMB) MB each).")
                                .font(.system(size: 11))
                                .foregroundColor(palette.secondaryText)
                        }
                        Spacer()
                        AquaToggle(
                            isOn: Binding(
                                get: { appState.settings.captureImages },
                                set: { v in appState.updateSettings { $0.captureImages = v } }
                            ),
                            palette: palette
                        )
                    }

                    AquaEtchedDivider(palette: palette)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Auto-Paste on Selection")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(palette.primaryText)
                            Text("Immediately press ⌘V into the active app after choosing a clip (requires Accessibility).")
                                .font(.system(size: 11))
                                .foregroundColor(palette.secondaryText)
                        }
                        Spacer()
                        AquaToggle(
                            isOn: Binding(
                                get: { appState.settings.autoPasteOnSelect },
                                set: { v in
                                    if v { _ = ClipboardMonitor.hasAccessibilityPermission(prompt: true) }
                                    appState.updateSettings { $0.autoPasteOnSelect = v }
                                }
                            ),
                            palette: palette
                        )
                    }

                    if appState.settings.autoPasteOnSelect && !ClipboardMonitor.hasAccessibilityPermission(prompt: false) {
                        HStack {
                            Text("Accessibility permission not yet granted.")
                                .font(.system(size: 11))
                                .foregroundColor(.orange)
                            Spacer()
                            Button("Grant Permission") {
                                _ = ClipboardMonitor.hasAccessibilityPermission(prompt: true)
                            }
                            .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .neutral, compact: true))
                        }
                    }
                }
            }
        }
    }

    // MARK: - Security Tab

    private var securityTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            AquaWell(palette: palette) {
                VStack(alignment: .leading, spacing: 10) {
                    sectionHeader(
                        "Encrypted Local Vault",
                        subtitle: AdaptiveKeyProvider.usesKeychain
                            ? "History is encrypted with AES-256-GCM using a 256-bit key stored in macOS Keychain."
                            : "History is encrypted with AES-256-GCM using a hardware-bound 256-bit key (0600) — zero Keychain prompts on unsigned builds."
                    )

                    HStack {
                        AquaBadge(text: "AES-256-GCM Active", icon: "checkmark.shield.fill", palette: palette, tinted: true)
                        AquaBadge(text: AdaptiveKeyProvider.storageLabel, icon: "key.fill", palette: palette, tinted: false)
                        Spacer()
                        Button("Reveal Vault Folder") {
                            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
                            let folder = appSupport.appendingPathComponent("iFanPaste", isDirectory: true)
                            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                            NSWorkspace.shared.open(folder)
                        }
                        .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .neutral, compact: true))
                    }

                    AquaEtchedDivider(palette: palette)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Require Touch ID / Password Lock")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(palette.primaryText)
                            Text("Lock your clipboard history whenever the popover closes.")
                                .font(.system(size: 11))
                                .foregroundColor(palette.secondaryText)
                        }
                        Spacer()
                        AquaToggle(
                            isOn: Binding(
                                get: { appState.settings.requireAuthToUnlock },
                                set: { v in appState.updateSettings { $0.requireAuthToUnlock = v } }
                            ),
                            palette: palette
                        )
                    }
                }
            }

            AquaWell(palette: palette) {
                VStack(alignment: .leading, spacing: 10) {
                    sectionHeader(
                        "Ignored Apps & Password Managers",
                        subtitle: "Concealed pasteboard types (1Password, Keychain, Bitwarden, etc.) are always skipped automatically."
                    )

                    HStack(spacing: 8) {
                        TextField("Add bundle ID (e.g. com.example.vault)", text: $newBundleID)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11.5))

                        Button("Add") {
                            let trimmed = newBundleID.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else { return }
                            appState.updateSettings {
                                if !$0.ignoredBundleIDs.contains(trimmed) {
                                    $0.ignoredBundleIDs.append(trimmed)
                                }
                            }
                            newBundleID = ""
                        }
                        .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .gel, compact: true))
                    }

                    ScrollView {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(appState.settings.ignoredBundleIDs, id: \.self) { bundle in
                                HStack {
                                    Text(bundle)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(palette.primaryText)
                                    Spacer()
                                    Button {
                                        appState.updateSettings {
                                            $0.ignoredBundleIDs.removeAll { $0 == bundle }
                                        }
                                    } label: {
                                        Image(systemName: "minus.circle.fill")
                                            .foregroundColor(palette.secondaryText)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                    .frame(height: 110)

                    HStack {
                        Spacer()
                        Button("Reset Defaults") {
                            appState.updateSettings { $0.ignoredBundleIDs = AppSettings.defaultIgnoredBundleIDs }
                        }
                        .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .neutral, compact: true))
                    }
                }
            }
        }
    }

    // MARK: - iCloud Sync Tab

    private var syncTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            AquaWell(palette: palette) {
                VStack(alignment: .leading, spacing: 12) {
                    sectionHeader(
                        "End-to-End Encrypted iCloud Sync",
                        subtitle: "Your clipboard vault is encrypted locally using PBKDF2 + AES-256-GCM before leaving your Mac."
                    )

                    Picker("Sync Engine", selection: Binding(
                        get: { appState.settings.syncMode },
                        set: { mode in appState.updateSettings { $0.syncMode = mode } }
                    )) {
                        ForEach(SyncBackendMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .pickerStyle(.radioGroup)
                    .font(.system(size: 12))

                    if appState.settings.syncMode == .cloudKit && !CloudKitEntitlementChecker.hasCloudKitEntitlement() {
                        Text("This build is not signed with Apple Developer CloudKit entitlements. For unsigned/open-source builds, choose \"iCloud Drive (Encrypted Vault)\" — it syncs automatically via macOS iCloud Drive!")
                            .font(.system(size: 11))
                            .foregroundColor(.orange)
                            .padding(8)
                            .background(RoundedRectangle(cornerRadius: 7).fill(Color.orange.opacity(0.12)))
                    }

                    AquaEtchedDivider(palette: palette)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("E2EE Sync Passphrase")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(palette.primaryText)
                            Spacer()
                            AquaBadge(
                                text: appState.syncPassphraseConfigured ? "Passphrase Saved" : "Not Set",
                                icon: appState.syncPassphraseConfigured ? "checkmark.circle.fill" : "exclamationmark.triangle.fill",
                                palette: palette,
                                tinted: appState.syncPassphraseConfigured
                            )
                        }
                        Text("Enter the same passphrase on all your Macs to derive the shared AES-256 sync key.")
                            .font(.system(size: 10.5))
                            .foregroundColor(palette.secondaryText)

                        HStack(spacing: 8) {
                            SecureField("Enter strong sync passphrase…", text: $passphraseInput)
                                .textFieldStyle(.roundedBorder)
                            Button("Save") {
                                appState.setSyncPassphrase(passphraseInput)
                                passphraseInput = ""
                            }
                            .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .gel, compact: true))
                        }
                    }

                    if appState.settings.syncMode == .iCloudDrive {
                        AquaEtchedDivider(palette: palette)

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Sync Folder")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(palette.primaryText)
                                Text(appState.settings.customSyncFolderPath ?? ICloudDriveSyncEngine.defaultICloudDriveFolder.path)
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(palette.secondaryText)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer()
                            Button("Choose…") {
                                chooseSyncFolder()
                            }
                            .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .neutral, compact: true))
                        }
                    }

                    AquaEtchedDivider(palette: palette)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Include Images in Sync")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(palette.primaryText)
                            Text("Keep off for faster, lightweight text & code sync.")
                                .font(.system(size: 10.5))
                                .foregroundColor(palette.secondaryText)
                        }
                        Spacer()
                        AquaToggle(
                            isOn: Binding(
                                get: { appState.settings.syncIncludeImages },
                                set: { v in appState.updateSettings { $0.syncIncludeImages = v } }
                            ),
                            palette: palette
                        )
                    }

                    HStack {
                        Text("Status: \(appState.syncStatus.label)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(palette.secondaryText)
                        Spacer()
                        Button {
                            Task { await appState.performSync() }
                        } label: {
                            Label("Sync Now", systemImage: "arrow.triangle.2.circlepath")
                        }
                        .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .gel, compact: true))
                        .disabled(appState.settings.syncMode == .disabled)
                    }
                }
            }
        }
    }

    // MARK: - Shortcuts Tab

    private var shortcutsTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            AquaWell(palette: palette) {
                VStack(alignment: .leading, spacing: 10) {
                    sectionHeader(
                        "Global Floating Panel Shortcut",
                        subtitle: "Summon a floating Aqua panel right near your mouse cursor from any app (clicking the menu bar icon opens the attached popover)."
                    )

                    HStack(spacing: 8) {
                        ForEach(GlobalHotKeyManager.presetShortcuts, id: \.label) { preset in
                            let selected = appState.settings.hotkeyKeyCode == preset.keyCode &&
                                appState.settings.hotkeyModifiers == preset.modifiers
                            Button(preset.label) {
                                appState.updateSettings {
                                    $0.hotkeyKeyCode = preset.keyCode
                                    $0.hotkeyModifiers = preset.modifiers
                                }
                            }
                            .buttonStyle(
                                AquaGelButtonStyle(
                                    palette: palette,
                                    variant: selected ? .gel : .neutral,
                                    compact: true
                                )
                            )
                        }
                    }
                }
            }

            AquaWell(palette: palette) {
                VStack(alignment: .leading, spacing: 8) {
                    sectionHeader("Popover Keyboard Navigation", subtitle: "Fast keyboard-first workflow inside the menu bar vault.")

                    shortcutRow("↑ / ↓", "Move selection up or down")
                    shortcutRow("↩ (Return)", "Copy selected item (and auto-paste if enabled)")
                    shortcutRow("⇧↩ (Shift+Return)", "Copy selected item as Plain Text")
                    shortcutRow("⌘1 – ⌘9", "Instantly copy top 9 items")
                    shortcutRow("⌘P", "Pin or unpin selected item")
                    shortcutRow("⌘⌫", "Delete selected item")
                    shortcutRow("Esc", "Close inspector or dismiss popover")
                }
            }
        }
    }

    private func shortcutRow(_ keys: String, _ desc: String) -> some View {
        HStack {
            Text(keys)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(palette.primaryText)
                .frame(width: 125, alignment: .leading)
            Text(desc)
                .font(.system(size: 11.5))
                .foregroundColor(palette.secondaryText)
            Spacer()
        }
    }

    private func sectionHeader(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(palette.primaryText)
            Text(subtitle)
                .font(.system(size: 11))
                .foregroundColor(palette.secondaryText)
        }
    }

    private func chooseSyncFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Select Sync Folder"
        if panel.runModal() == .OK, let url = panel.url {
            appState.updateSettings { $0.customSyncFolderPath = url.path }
        }
    }
}
