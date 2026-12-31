import AppKit
import Carbon
import SwiftUI

@main
enum iFanPasteEntry {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

/// Borderless floating Aqua NSPanel summoned by the global keyboard shortcut (⌘⇧V).
final class AquaFloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate, NSWindowDelegate {
    private var statusItem: NSStatusItem?
    private let popover = NSPopover()
    private var floatingPanel: AquaFloatingPanel?
    private var settingsWindow: NSWindow?
    private var aboutWindow: NSWindow?
    private var localKeyMonitor: Any?
    private var previousFrontmostApp: NSRunningApplication?
    private lazy var appState = AppState()

    private var isFloatingPanelVisible: Bool {
        floatingPanel?.isVisible == true
    }

    private var isAnyVaultUIVisible: Bool {
        popover.isShown || isFloatingPanelVisible
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupCallbacks()
        setupStatusItem()
        setupPopover()
        appState.registerGlobalHotKey()
    }

    func applicationWillTerminate(_ notification: Notification) {
        appState.cleanupTemporaryExports()
        removeKeyboardMonitor()
    }

    private func setupCallbacks() {
        appState.onToggleFloatingPanel = { [weak self] in
            self?.toggleFloatingPanel()
        }
        appState.onCloseActiveUI = { [weak self] restorePrevious in
            self?.closeAllVaultUI(restorePreviousApp: restorePrevious)
        }
        appState.onOpenSettings = { [weak self] in
            self?.openSettingsWindow()
        }
        appState.onOpenAbout = { [weak self] in
            self?.openAboutWindow()
        }
        appState.onAppearanceChanged = { [weak self] appearance in
            self?.applyAppearance(appearance)
        }
    }

    private func applyAppearance(_ appearance: NSAppearance?) {
        popover.appearance = appearance
        if let popoverWindow = popover.contentViewController?.view.window {
            popoverWindow.appearance = appearance
            popoverWindow.childWindows?.forEach { $0.appearance = appearance }
        }
        if let panel = floatingPanel {
            panel.appearance = appearance
            panel.childWindows?.forEach { $0.appearance = appearance }
        }
        settingsWindow?.appearance = appearance
        aboutWindow?.appearance = appearance
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            let image = NSImage(systemSymbolName: "doc.on.clipboard.fill", accessibilityDescription: "iFanPaste")
            image?.isTemplate = true
            button.image = image
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.toolTip = "iFanPaste — Encrypted Aqua Clipboard Vault"
        }
        self.statusItem = item
    }

    private func setupPopover() {
        popover.contentSize = NSSize(width: 430, height: 560)
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        popover.appearance = appState.windowAppearance
        popover.contentViewController = NSHostingController(
            rootView: PopoverContentView(appState: appState, isFloatingPanel: false)
        )
    }

    private func ensureFloatingPanel() -> AquaFloatingPanel {
        if let existing = floatingPanel {
            return existing
        }

        let size = NSSize(width: 460, height: 540)
        let panel = AquaFloatingPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.appearance = appState.windowAppearance
        panel.delegate = self
        panel.contentViewController = NSHostingController(
            rootView: PopoverContentView(
                appState: appState,
                isFloatingPanel: true,
                onDismissFloating: { [weak self] in
                    self?.closeFloatingPanel(restorePreviousApp: true)
                }
            )
        )
        self.floatingPanel = panel
        return panel
    }

    private func rememberPreviousFrontmostApp() {
        let front = NSWorkspace.shared.frontmostApplication
        if front?.bundleIdentifier != Bundle.main.bundleIdentifier {
            previousFrontmostApp = front
        }
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            toggleMenuBarPopover()
            return
        }
        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            showContextMenu(from: sender)
        } else {
            toggleMenuBarPopover()
        }
    }

    private func showContextMenu(from button: NSStatusBarButton) {
        let menu = NSMenu()
        menu.addItem(withTitle: "Open Menu Bar Popover", action: #selector(menuOpenPopover), keyEquivalent: "")
        menu.addItem(
            withTitle: "Open Floating Panel (\(GlobalHotKeyManager.displayString(keyCode: appState.settings.hotkeyKeyCode, modifiers: appState.settings.hotkeyModifiers)))",
            action: #selector(menuOpenFloatingPanel),
            keyEquivalent: ""
        )
        menu.addItem(
            withTitle: appState.isPaused ? "Resume Capture" : "Pause Capture",
            action: #selector(menuTogglePause),
            keyEquivalent: ""
        )
        if appState.settings.syncMode != .disabled {
            menu.addItem(withTitle: "Sync iCloud Vault Now", action: #selector(menuSyncNow), keyEquivalent: "")
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Preferences…", action: #selector(menuOpenSettings), keyEquivalent: ",")
        menu.addItem(withTitle: "About iFanPaste", action: #selector(menuOpenAbout), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit iFanPaste", action: #selector(menuQuit), keyEquivalent: "q")

        for item in menu.items {
            item.target = self
        }
        statusItem?.menu = menu
        button.performClick(nil)
        statusItem?.menu = nil
    }

    @objc private func menuOpenPopover() { toggleMenuBarPopover() }
    @objc private func menuOpenFloatingPanel() { toggleFloatingPanel() }
    @objc private func menuTogglePause() { appState.isPaused.toggle() }
    @objc private func menuSyncNow() { Task { await appState.performSync() } }
    @objc private func menuOpenSettings() { openSettingsWindow() }
    @objc private func menuOpenAbout() { openAboutWindow() }
    @objc private func menuQuit() { NSApp.terminate(nil) }

    // MARK: - Attached Menu Bar Popover (Menu Bar Icon Click)

    func toggleMenuBarPopover() {
        if isFloatingPanelVisible {
            closeFloatingPanel(restorePreviousApp: false)
        }
        if popover.isShown {
            closePopover(restorePreviousApp: false)
        } else {
            showPopover()
        }
    }

    private func showPopover() {
        guard let button = statusItem?.button else { return }
        rememberPreviousFrontmostApp()
        popover.appearance = appState.windowAppearance
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.appearance = appState.windowAppearance
        popover.contentViewController?.view.window?.makeKey()
        installKeyboardMonitor()
    }

    private func closePopover(restorePreviousApp: Bool) {
        if popover.isShown {
            popover.performClose(nil)
        }
        if !isAnyVaultUIVisible {
            removeKeyboardMonitor()
            appState.lockVaultIfEnabled()
        }
        if restorePreviousApp {
            previousFrontmostApp?.activate()
        }
    }

    func popoverDidClose(_ notification: Notification) {
        if !isAnyVaultUIVisible {
            removeKeyboardMonitor()
            appState.lockVaultIfEnabled()
        }
    }

    // MARK: - Dedicated Floating Aqua Panel (Global Shortcut ⌘⇧V)

    func toggleFloatingPanel() {
        if popover.isShown {
            closePopover(restorePreviousApp: false)
        }
        if isFloatingPanelVisible {
            closeFloatingPanel(restorePreviousApp: true)
        } else {
            showFloatingPanel()
        }
    }

    private func showFloatingPanel() {
        rememberPreviousFrontmostApp()
        let panel = ensureFloatingPanel()
        panel.appearance = appState.windowAppearance
        positionFloatingPanelNearMouse(panel)
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        installKeyboardMonitor()
    }

    private func closeFloatingPanel(restorePreviousApp: Bool) {
        floatingPanel?.orderOut(nil)
        if !isAnyVaultUIVisible {
            removeKeyboardMonitor()
            appState.lockVaultIfEnabled()
        }
        if restorePreviousApp {
            previousFrontmostApp?.activate()
        }
    }

    private func positionFloatingPanelNearMouse(_ panel: NSPanel) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main
        guard let visibleFrame = screen?.visibleFrame else {
            panel.center()
            return
        }

        let panelSize = panel.frame.size
        let margin: CGFloat = 12
        let cursorGap: CGFloat = 14

        // Prefer opening to the right of the cursor; flip to the left if too close to the right edge.
        let rightCandidateX = mouse.x + cursorGap
        let desiredX: CGFloat
        if rightCandidateX + panelSize.width <= visibleFrame.maxX - margin {
            desiredX = rightCandidateX
        } else {
            desiredX = mouse.x - panelSize.width - cursorGap
        }

        // Align the upper portion of the panel near the cursor so search & top items are right at hand.
        let desiredY = mouse.y - panelSize.height + 36

        let minX = visibleFrame.minX + margin
        let maxX = max(minX, visibleFrame.maxX - panelSize.width - margin)
        let minY = visibleFrame.minY + margin
        let maxY = max(minY, visibleFrame.maxY - panelSize.height - margin)

        let clampedX = min(max(desiredX, minX), maxX)
        let clampedY = min(max(desiredY, minY), maxY)
        panel.setFrameOrigin(NSPoint(x: round(clampedX), y: round(clampedY)))
    }

    func windowDidResignKey(_ notification: Notification) {
        guard let panel = floatingPanel,
              notification.object as? NSWindow === panel,
              panel.isVisible else {
            return
        }
        // Keep the floating panel open while an internal popover (e.g. quick theme picker) is attached
        if panel.attachedSheet != nil || (panel.childWindows?.isEmpty == false) {
            return
        }
        closeFloatingPanel(restorePreviousApp: false)
    }

    private func closeAllVaultUI(restorePreviousApp: Bool) {
        if popover.isShown {
            popover.performClose(nil)
        }
        if isFloatingPanelVisible {
            floatingPanel?.orderOut(nil)
        }
        removeKeyboardMonitor()
        appState.lockVaultIfEnabled()
        if restorePreviousApp {
            previousFrontmostApp?.activate()
        }
    }

    // MARK: - Keyboard Navigation (Shared by Popover & Floating Panel)

    private func installKeyboardMonitor() {
        removeKeyboardMonitor()
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.isAnyVaultUIVisible, !self.appState.isVaultLocked else {
                return event
            }
            return self.handleVaultKeyEvent(event)
        }
    }

    private func removeKeyboardMonitor() {
        if let monitor = localKeyMonitor {
            NSEvent.removeMonitor(monitor)
            localKeyMonitor = nil
        }
    }

    private func handleVaultKeyEvent(_ event: NSEvent) -> NSEvent? {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        // Escape: close detail inspector or active UI
        if event.keyCode == 53 {
            if appState.detailPreviewItem != nil {
                appState.detailPreviewItem = nil
            } else {
                closeAllVaultUI(restorePreviousApp: true)
            }
            return nil
        }

        // Down / Up arrows
        if event.keyCode == 125 {
            appState.moveSelection(delta: 1)
            return nil
        }
        if event.keyCode == 126 {
            appState.moveSelection(delta: -1)
            return nil
        }

        // Return / Shift+Return
        if event.keyCode == 36 || event.keyCode == 76 {
            appState.pasteSelected(plainTextOnly: flags.contains(.shift))
            return nil
        }

        // Cmd+, opens preferences
        if flags == .command && event.charactersIgnoringModifiers == "," {
            openSettingsWindow()
            return nil
        }

        // Cmd+P pins selected item
        if flags == .command && event.charactersIgnoringModifiers?.lowercased() == "p" {
            if let id = appState.selectedItemID,
               let item = appState.filteredItems.first(where: { $0.id == id }) {
                appState.togglePin(item)
                return nil
            }
        }

        // Cmd+Backspace deletes selected item
        if flags == .command && event.keyCode == 51 {
            if let id = appState.selectedItemID,
               let item = appState.filteredItems.first(where: { $0.id == id }) {
                appState.deleteItem(item)
                return nil
            }
        }

        // Cmd+1..9 quick copy
        if flags == .command,
           let chars = event.charactersIgnoringModifiers,
           let digit = Int(chars),
           (1...9).contains(digit) {
            let list = appState.filteredItems
            if digit - 1 < list.count {
                appState.selectItem(list[digit - 1])
                return nil
            }
        }

        return event
    }

    // MARK: - Preferences & About Windows

    func openSettingsWindow() {
        closeAllVaultUI(restorePreviousApp: false)
        if let existing = settingsWindow {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 510),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "iFanPaste Preferences"
        window.isReleasedWhenClosed = false
        window.appearance = appState.windowAppearance
        window.center()
        window.contentViewController = NSHostingController(rootView: SettingsView(appState: appState))
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.settingsWindow = window
    }

    func openAboutWindow() {
        closeAllVaultUI(restorePreviousApp: false)
        if let existing = aboutWindow {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 310),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "About iFanPaste"
        window.isReleasedWhenClosed = false
        window.appearance = appState.windowAppearance
        window.center()
        window.contentViewController = NSHostingController(rootView: AboutView(appState: appState))
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.aboutWindow = window
    }
}
