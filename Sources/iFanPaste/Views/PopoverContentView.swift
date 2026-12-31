import AppKit
import iFanPasteCore
import SwiftUI

struct PopoverContentView: View {
    @ObservedObject var appState: AppState
    var isFloatingPanel: Bool = false
    var onDismissFloating: (() -> Void)? = nil
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var isSearchFocused: Bool
    @State private var showThemeQuickPicker = false
    @State private var showClearConfirmation = false

    private var effectiveColorScheme: ColorScheme {
        appState.resolvedColorScheme(system: colorScheme)
    }

    private var palette: AquaPalette {
        AquaPalette(tint: appState.settings.gelTint, colorScheme: effectiveColorScheme)
    }

    var body: some View {
        let content = ZStack {
            AquaPinstripeBackground(
                palette: palette,
                showPinstripes: appState.settings.showPinstripes
            )

            VStack(spacing: 0) {
                headerChrome

                if appState.isVaultLocked {
                    lockedVaultView
                } else {
                    searchAndFilterSection

                    if let previewItem = appState.detailPreviewItem {
                        detailInspectorView(previewItem)
                            .transition(.opacity)
                    } else {
                        historyListSection
                    }
                }

                footerChrome
            }

            if let toast = appState.toastMessage {
                VStack {
                    Spacer()
                    toastBanner(toast)
                        .padding(.bottom, 46)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .animation(.spring(response: 0.28, dampingFraction: 0.8), value: appState.toastMessage)
            }
        }
        .frame(width: isFloatingPanel ? 460 : 430, height: isFloatingPanel ? 540 : 560)
        .onAppear {
            if appState.selectedItemID == nil {
                appState.selectedItemID = appState.filteredItems.first?.id
            }
            if isFloatingPanel && !appState.isVaultLocked {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    isSearchFocused = true
                }
            }
        }

        if isFloatingPanel {
            let panelShape = RoundedRectangle(cornerRadius: 13, style: .continuous)
            content
                .clipShape(panelShape)
                .overlay(
                    panelShape.strokeBorder(
                        palette.isDark ? Color.white.opacity(0.22) : Color.black.opacity(0.24),
                        lineWidth: 1.0
                    )
                )
                .preferredColorScheme(appState.preferredColorScheme)
        } else {
            content
                .preferredColorScheme(appState.preferredColorScheme)
        }
    }

    // MARK: - Brushed Chrome Header

    private var headerChrome: some View {
        AquaChromeBar(palette: palette, edge: .top) {
            HStack(spacing: 8) {
                // Glossy Aqua Mini Emblem
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: palette.gelTop, location: 0),
                                    .init(color: palette.gelMid, location: 0.52),
                                    .init(color: palette.gelBottom, location: 1)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.65), Color.white.opacity(0.05)],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                        .padding(1.5)
                    Image(systemName: "doc.on.clipboard.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.35), radius: 0.5, y: -0.5)
                }
                .frame(width: 26, height: 26)
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(palette.gelBorder, lineWidth: 0.8)
                )
                .shadow(color: palette.gelGlow, radius: 2, y: 1)

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text("iFanPaste")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(palette.primaryText)
                            .shadow(color: palette.etchedLightLine, radius: 0, y: 1)

                        AquaBadge(
                            text: "\(appState.activeItems.count)",
                            palette: palette,
                            tinted: false
                        )
                    }
                    Text(appState.isPaused ? "Capture Paused" : "AES-256 Encrypted Vault")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(appState.isPaused ? Color.orange : palette.secondaryText)
                }

                Spacer()

                // Quick Theme & Tint Swatch Popover
                Button {
                    showThemeQuickPicker.toggle()
                } label: {
                    AquaGemSwatch(
                        tint: appState.settings.gelTint,
                        isSelected: false,
                        colorScheme: effectiveColorScheme,
                        size: 18
                    )
                    .padding(3)
                }
                .buttonStyle(.plain)
                .help("Aqua Appearance & Gel Tint")
                .popover(isPresented: $showThemeQuickPicker, arrowEdge: .bottom) {
                    quickThemePopover
                }

                // Pause / Resume Capture
                Button {
                    appState.isPaused.toggle()
                    appState.showToast(appState.isPaused ? "Clipboard Capture Paused" : "Clipboard Capture Resumed")
                } label: {
                    Image(systemName: appState.isPaused ? "play.fill" : "pause.fill")
                        .frame(width: 12, height: 12)
                }
                .buttonStyle(
                    AquaGelButtonStyle(
                        palette: palette,
                        variant: appState.isPaused ? .gel : .neutral,
                        compact: true
                    )
                )
                .help(appState.isPaused ? "Resume Capture" : "Pause Capture")

                // Preferences
                Button {
                    appState.onOpenSettings?()
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .frame(width: 12, height: 12)
                }
                .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .neutral, compact: true))
                .help("Preferences (⌘,)")

                if isFloatingPanel {
                    Button {
                        onDismissFloating?()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .frame(width: 12, height: 12)
                    }
                    .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .neutral, compact: true))
                    .help("Close Floating Panel (Esc)")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
        }
    }

    private var quickThemePopover: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Aqua Theme")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(palette.primaryText)

            AquaSegmentedControl(
                options: AquaAppearanceMode.allCases,
                selection: Binding(
                    get: { appState.settings.appearanceMode },
                    set: { mode in appState.updateSettings { $0.appearanceMode = mode } }
                ),
                palette: palette,
                compact: true,
                label: { $0.displayName }
            )

            VStack(alignment: .leading, spacing: 6) {
                Text("Gel Tint")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(palette.secondaryText)

                HStack(spacing: 10) {
                    ForEach(AquaGelTint.allCases) { tint in
                        Button {
                            appState.updateSettings { $0.gelTint = tint }
                        } label: {
                            AquaGemSwatch(
                                tint: tint,
                                isSelected: appState.settings.gelTint == tint,
                                colorScheme: effectiveColorScheme,
                                size: 22
                            )
                        }
                        .buttonStyle(.plain)
                        .help(tint.displayName)
                    }
                }
            }

            HStack {
                Text("Classic Pinstripes")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(palette.primaryText)
                Spacer()
                AquaToggle(
                    isOn: Binding(
                        get: { appState.settings.showPinstripes },
                        set: { value in appState.updateSettings { $0.showPinstripes = value } }
                    ),
                    palette: palette
                )
            }
        }
        .padding(14)
        .frame(width: 245)
        .background(AquaPinstripeBackground(palette: palette, showPinstripes: appState.settings.showPinstripes))
        .preferredColorScheme(appState.preferredColorScheme)
    }

    // MARK: - Search & Filter Strip

    private var searchAndFilterSection: some View {
        VStack(spacing: 8) {
            AquaSearchField(
                text: $appState.searchText,
                palette: palette,
                placeholder: "Search history, apps, hex colors…",
                isFocused: $isSearchFocused
            )

            AquaSegmentedControl(
                options: HistoryFilter.allCases,
                selection: $appState.activeFilter,
                palette: palette,
                compact: true,
                label: { $0.rawValue }
            )
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    // MARK: - History List

    private var historyListSection: some View {
        let items = appState.filteredItems

        return Group {
            if items.isEmpty {
                AquaWell(palette: palette, padding: 24) {
                    VStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(
                                    LinearGradient(
                                        colors: [palette.gelTop.opacity(0.25), palette.gelBottom.opacity(0.12)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .frame(width: 52, height: 52)
                            Image(systemName: appState.searchText.isEmpty ? "doc.on.clipboard" : "magnifyingglass")
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundColor(palette.accentSolid)
                        }

                        Text(appState.searchText.isEmpty ? "No Clips Yet" : "No Matching Clips")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(palette.primaryText)

                        Text(
                            appState.searchText.isEmpty
                                ? "Copy text, links, code, hex colors, images, or files anywhere on your Mac. Everything is encrypted at rest with AES-256."
                                : "Try a different keyword or switch back to the All tab."
                        )
                        .font(.system(size: 11.5))
                        .foregroundColor(palette.secondaryText)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 280)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
            } else {
                AquaWell(palette: palette, padding: 6) {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 5) {
                                ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                                    ClipboardRowView(
                                        item: item,
                                        index: idx,
                                        isSelected: appState.selectedItemID == item.id,
                                        palette: palette,
                                        onSelect: { appState.selectItem(item) },
                                        onCopyPlain: { appState.selectItem(item, plainTextOnly: true) },
                                        onInspect: {
                                            withAnimation(.easeInOut(duration: 0.16)) {
                                                appState.detailPreviewItem = item
                                            }
                                        },
                                        onTogglePin: { appState.togglePin(item) },
                                        onDelete: { appState.deleteItem(item) }
                                    )
                                    .id(item.id)
                                }
                            }
                            .padding(2)
                        }
                        .onChangeCompat(of: appState.selectedItemID) { newID in
                            if let newID {
                                withAnimation(.easeOut(duration: 0.12)) {
                                    proxy.scrollTo(newID, anchor: .center)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
            }
        }
        .frame(maxHeight: .infinity)
    }

    // MARK: - Detail Inspector View

    private func detailInspectorView(_ item: ClipboardItem) -> some View {
        AquaWell(palette: palette, padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            appState.detailPreviewItem = nil
                        }
                    } label: {
                        Label("Back", systemImage: "chevron.left")
                    }
                    .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .neutral, compact: true))

                    Spacer()

                    AquaBadge(text: item.kind.displayName, icon: item.kind.symbolName, palette: palette, tinted: true)

                    if let app = item.sourceAppName {
                        AquaBadge(text: app, palette: palette, tinted: false)
                    }
                }

                AquaEtchedDivider(palette: palette)

                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        if item.kind == .color, let hex = item.hexColor, let swatch = Color(hexString: hex) {
                            HStack(spacing: 12) {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(swatch)
                                    .frame(width: 64, height: 64)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .strokeBorder(Color.black.opacity(0.2), lineWidth: 1)
                                    )
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(hex)
                                        .font(.system(size: 20, weight: .bold, design: .monospaced))
                                        .foregroundColor(palette.primaryText)
                                    Text("Detected Hex Color Swatch")
                                        .font(.system(size: 11))
                                        .foregroundColor(palette.secondaryText)
                                }
                            }
                        } else if item.kind == .image, let data = item.imageData, let nsImage = NSImage(data: data) {
                            Image(nsImage: nsImage)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(maxWidth: .infinity, maxHeight: 260)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .strokeBorder(palette.wellBorder, lineWidth: 0.8)
                                )
                        } else if item.kind == .file {
                            ForEach(item.fileURLs, id: \.self) { path in
                                HStack(spacing: 6) {
                                    Image(systemName: "doc.fill")
                                        .foregroundColor(palette.accentSolid)
                                    Text(path)
                                        .font(.system(size: 11.5, design: .monospaced))
                                        .foregroundColor(palette.primaryText)
                                        .textSelection(.enabled)
                                }
                            }
                        } else if let text = item.plainText {
                            Text(text)
                                .font(
                                    item.kind == .code
                                        ? .system(size: 11.5, design: .monospaced)
                                        : .system(size: 12.5)
                                )
                                .foregroundColor(palette.primaryText)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                AquaEtchedDivider(palette: palette)

                HStack(spacing: 8) {
                    Button {
                        appState.selectItem(item)
                    } label: {
                        Label("Copy", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .gel, compact: true))

                    if item.kind != .image && item.kind != .file {
                        Button {
                            appState.selectItem(item, plainTextOnly: true)
                        } label: {
                            Text("Plain Text")
                        }
                        .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .neutral, compact: true))
                    }

                    Spacer()

                    Button {
                        appState.togglePin(item)
                    } label: {
                        Image(systemName: item.isPinned ? "pin.slash.fill" : "pin")
                    }
                    .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .neutral, compact: true))

                    Button {
                        appState.deleteItem(item)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .destructive, compact: true))
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
        .frame(maxHeight: .infinity)
    }

    // MARK: - Locked Vault Screen

    private var lockedVaultView: some View {
        VStack(spacing: 14) {
            Spacer()
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [palette.gelTop, palette.gelMid, palette.gelBottom],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 64, height: 64)
                    .shadow(color: palette.gelGlow, radius: 6, y: 2)
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundColor(.white)
            }

            Text("Clipboard Vault Locked")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(palette.primaryText)

            Text("Authenticate with Touch ID or your macOS password to view your encrypted history.")
                .font(.system(size: 12))
                .foregroundColor(palette.secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 270)

            Button {
                Task { await appState.unlockVault() }
            } label: {
                Label("Unlock Vault", systemImage: "touchid")
            }
            .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .gel))
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Bottom Brushed Chrome Footer

    private var footerChrome: some View {
        AquaChromeBar(palette: palette, edge: .bottom) {
            HStack(spacing: 8) {
                if appState.settings.syncMode != .disabled {
                    Button {
                        Task { await appState.performSync() }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: appState.syncStatus == .syncing ? "arrow.triangle.2.circlepath" : "icloud.fill")
                                .font(.system(size: 10.5))
                            Text(appState.syncStatus.label)
                                .font(.system(size: 10.5, weight: .medium))
                                .lineLimit(1)
                        }
                        .foregroundColor(palette.secondaryText)
                    }
                    .buttonStyle(.plain)
                    .help("Click to sync encrypted vault now")
                } else {
                    HStack(spacing: 4) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 10))
                            .foregroundColor(palette.accentSolid)
                        Text(AdaptiveKeyProvider.storageLabel)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(palette.secondaryText)
                    }
                }

                Spacer()

                Text(GlobalHotKeyManager.displayString(
                    keyCode: appState.settings.hotkeyKeyCode,
                    modifiers: appState.settings.hotkeyModifiers
                ))
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundColor(palette.tertiaryText)

                Menu {
                    Button("Clear Unpinned History") {
                        appState.clearHistory(includePinned: false)
                    }
                    Button("Clear Entire Vault (Including Pinned)", role: .destructive) {
                        showClearConfirmation = true
                    }
                    Divider()
                    if appState.settings.requireAuthToUnlock {
                        Button("Lock Vault Now") {
                            appState.isVaultLocked = true
                        }
                    }
                    Button("About iFanPaste") {
                        appState.onOpenAbout?()
                    }
                    Button("Quit iFanPaste") {
                        NSApp.terminate(nil)
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(palette.primaryText)
                        .frame(width: 24, height: 20)
                        .background(
                            Capsule().fill(
                                LinearGradient(
                                    colors: [palette.neutralTop, palette.neutralMid, palette.neutralBottom],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        )
                        .overlay(
                            Capsule().strokeBorder(palette.neutralBorder, lineWidth: 0.75)
                        )
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("More Actions")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
        }
        .alert("Clear Entire Vault?", isPresented: $showClearConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Clear All", role: .destructive) {
                appState.clearHistory(includePinned: true)
            }
        } message: {
            Text("This will remove all clipboard items, including pinned snippets.")
        }
    }

    private func toastBanner(_ message: String) -> some View {
        Text(message)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(
                ZStack {
                    Capsule().fill(
                        LinearGradient(
                            colors: [palette.gelTop, palette.gelMid, palette.gelBottom],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    Capsule().strokeBorder(palette.gelBorder, lineWidth: 0.8)
                }
            )
            .shadow(color: Color.black.opacity(0.28), radius: 5, y: 2)
    }
}

private extension View {
    @ViewBuilder
    func onChangeCompat<V: Equatable>(of value: V, perform action: @escaping (V) -> Void) -> some View {
        if #available(macOS 14.0, *) {
            self.onChange(of: value) { _, newValue in
                action(newValue)
            }
        } else {
            self.onChange(of: value, perform: action)
        }
    }
}
