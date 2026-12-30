import AppKit
import Foundation
import iFanPasteCore

@MainActor
final class ClipboardMonitor {
    private let pasteboard = NSPasteboard.general
    private var timer: Timer?
    private var lastChangeCount: Int
    private var ignoredChangeCount: Int?

    var isPaused: Bool = false
    var settingsProvider: () -> AppSettings
    var onCapture: (ClipboardItem) -> Void

    init(
        settingsProvider: @escaping () -> AppSettings,
        onCapture: @escaping (ClipboardItem) -> Void
    ) {
        self.settingsProvider = settingsProvider
        self.onCapture = onCapture
        self.lastChangeCount = pasteboard.changeCount
    }

    func start() {
        stop()
        lastChangeCount = pasteboard.changeCount
        let timer = Timer(timeInterval: 0.4, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.pollPasteboard()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private static var imageExportDirectory: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return caches.appendingPathComponent("iFanPaste/ClipboardExport", isDirectory: true)
    }

    func cleanupExportedImages() {
        try? FileManager.default.removeItem(at: Self.imageExportDirectory)
    }

    func writeToPasteboard(_ item: ClipboardItem, plainTextOnly: Bool = false) {
        pasteboard.clearContents()

        switch item.kind {
        case .image:
            if let data = item.imageData {
                let pbItem = NSPasteboardItem()
                // Materialize a temporary .png file and expose public.file-url so macOS Finder (⌘V)
                // can paste the image directly as a .png file (AppKit auto-bridges NSFilenamesPboardType).
                if let exportedURL = exportTemporaryImage(pngData: data, itemID: item.id) {
                    pbItem.setString(exportedURL.absoluteString, forType: .fileURL)
                }
                pbItem.setData(data, forType: .png)
                if let image = NSImage(data: data), let tiff = image.tiffRepresentation {
                    pbItem.setData(tiff, forType: .tiff)
                }
                pasteboard.writeObjects([pbItem])
            }
        case .file:
            let urls = item.fileURLs.map { URL(fileURLWithPath: $0) as NSURL }
            if !urls.isEmpty {
                pasteboard.writeObjects(urls)
            } else if let text = item.plainText {
                pasteboard.setString(text, forType: .string)
            }
        default:
            let pbItem = NSPasteboardItem()
            if !plainTextOnly, let rtf = item.rtfData {
                pbItem.setData(rtf, forType: .rtf)
            }
            if let text = item.plainText {
                pbItem.setString(text, forType: .string)
            }
            pasteboard.writeObjects([pbItem])
        }

        // Prevent re-capturing our own write
        ignoredChangeCount = pasteboard.changeCount
        lastChangeCount = pasteboard.changeCount
    }

    private func exportTemporaryImage(pngData: Data, itemID: UUID) -> URL? {
        let fm = FileManager.default
        let dir = Self.imageExportDirectory
        do {
            if !fm.fileExists(atPath: dir.path) {
                try fm.createDirectory(at: dir, withIntermediateDirectories: true)
                try? fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dir.path)
            }

            // Prune older exported files, keeping the most recent 8
            if let existing = try? fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.contentModificationDateKey],
                options: .skipsHiddenFiles
            ), existing.count >= 8 {
                let sorted = existing.sorted { lhs, rhs in
                    let d1 = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                    let d2 = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                    return d1 > d2
                }
                for old in sorted.dropFirst(7) {
                    try? fm.removeItem(at: old)
                }
            }

            let formatter = DateFormatter()
            formatter.dateFormat = "yyyyMMdd-HHmmss"
            let shortID = itemID.uuidString.prefix(6)
            let filename = "iFanPaste-\(formatter.string(from: Date()))-\(shortID).png"
            let fileURL = dir.appendingPathComponent(filename)
            try pngData.write(to: fileURL, options: [.atomic])
            try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
            return fileURL
        } catch {
            return nil
        }
    }

    static func hasAccessibilityPermission(prompt: Bool = false) -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    static func simulateCommandV() {
        guard hasAccessibilityPermission(prompt: false) else { return }
        let source = CGEventSource(stateID: .hidSystemState)
        let vKeyCode: CGKeyCode = 9
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: true)
        keyDown?.flags = .maskCommand
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: false)
        keyUp?.flags = .maskCommand
        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)
    }

    private func pollPasteboard() {
        let currentCount = pasteboard.changeCount
        guard currentCount != lastChangeCount else { return }
        lastChangeCount = currentCount

        if let ignored = ignoredChangeCount, ignored == currentCount {
            ignoredChangeCount = nil
            return
        }
        guard !isPaused else { return }

        let settings = settingsProvider()
        let rawTypes = (pasteboard.types ?? []).map { $0.rawValue }
        let frontApp = NSWorkspace.shared.frontmostApplication
        let sourceBundle = frontApp?.bundleIdentifier
        let sourceName = frontApp?.localizedName

        if PrivacyFilter.shouldIgnore(
            pasteboardTypes: rawTypes,
            sourceBundleID: sourceBundle,
            ignoredBundleIDs: settings.ignoredBundleIDs
        ) {
            return
        }

        if let captured = extractItem(
            settings: settings,
            sourceName: sourceName,
            sourceBundle: sourceBundle
        ) {
            onCapture(captured)
        }
    }

    private func extractItem(
        settings: AppSettings,
        sourceName: String?,
        sourceBundle: String?
    ) -> ClipboardItem? {
        // 1. File URLs (Finder copy)
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           !urls.isEmpty {
            let paths = urls.map { $0.path }
            let joined = paths.joined(separator: "\n")
            let hash = ClipboardItem.sha256Hex(for: "file:\(joined)")
            return ClipboardItem(
                contentHash: hash,
                kind: .file,
                plainText: joined,
                fileURLs: paths,
                sourceAppName: sourceName,
                sourceAppBundleID: sourceBundle
            )
        }

        // 2. Text / Rich Text / Link / Code / Color
        if let plain = pasteboard.string(forType: .string), !plain.isEmpty {
            let rtfData = pasteboard.data(forType: .rtf)
            let (kind, hexColor) = ContentClassifier.classifyText(plain, hasRTF: rtfData != nil)
            let hash = ClipboardItem.sha256Hex(for: "text:\(plain)")
            return ClipboardItem(
                contentHash: hash,
                kind: kind,
                plainText: plain,
                rtfData: rtfData,
                sourceAppName: sourceName,
                sourceAppBundleID: sourceBundle,
                hexColor: hexColor
            )
        }

        // 3. Images
        if settings.captureImages,
           let image = NSImage(pasteboard: pasteboard),
           let pngPayload = Self.compressImageToPNG(image, maxBytes: settings.maxImageSizeMB * 1024 * 1024) {
            let hash = ClipboardItem.sha256Hex(for: pngPayload.data)
            return ClipboardItem(
                contentHash: hash,
                kind: .image,
                imageData: pngPayload.data,
                imageWidth: pngPayload.width,
                imageHeight: pngPayload.height,
                sourceAppName: sourceName,
                sourceAppBundleID: sourceBundle
            )
        }

        return nil
    }

    private static func compressImageToPNG(
        _ image: NSImage,
        maxBytes: Int
    ) -> (data: Data, width: Int, height: Int)? {
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else {
            return nil
        }

        let width = rep.pixelsWide
        let height = rep.pixelsHigh
        if let png = rep.representation(using: .png, properties: [:]), png.count <= maxBytes {
            return (png, width, height)
        }

        // Downscale if larger than maxBytes
        let maxDim: CGFloat = 1600
        let scale = min(1.0, maxDim / max(CGFloat(width), CGFloat(height), 1))
        let newW = max(1, Int(CGFloat(width) * scale))
        let newH = max(1, Int(CGFloat(height) * scale))

        let resized = NSImage(size: NSSize(width: newW, height: newH))
        resized.lockFocus()
        image.draw(in: NSRect(x: 0, y: 0, width: newW, height: newH))
        resized.unlockFocus()

        guard let resizedTiff = resized.tiffRepresentation,
              let resizedRep = NSBitmapImageRep(data: resizedTiff),
              let png = resizedRep.representation(using: .png, properties: [:]),
              png.count <= maxBytes else {
            return nil
        }
        return (png, newW, newH)
    }
}
