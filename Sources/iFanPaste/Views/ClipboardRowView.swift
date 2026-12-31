import AppKit
import iFanPasteCore
import SwiftUI

@MainActor
final class AppIconCache {
    static let shared = AppIconCache()
    private var cache: [String: NSImage] = [:]

    func icon(forBundleID bundleID: String?) -> NSImage? {
        guard let bundleID, !bundleID.isEmpty else { return nil }
        if let cached = cache[bundleID] { return cached }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            return nil
        }
        let img = NSWorkspace.shared.icon(forFile: url.path)
        cache[bundleID] = img
        return img
    }
}

struct ClipboardRowView: View {
    let item: ClipboardItem
    let index: Int
    let isSelected: Bool
    let palette: AquaPalette
    let onSelect: () -> Void
    let onCopyPlain: () -> Void
    let onInspect: () -> Void
    let onTogglePin: () -> Void
    let onDelete: () -> Void

    @State private var isHoveringRow = false
    @State private var isHoveringPreview = false
    @State private var showHoverPreview = false
    @State private var hoverWorkItem: DispatchWorkItem?

    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f
    }()

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)

        HStack(alignment: item.isMultiline ? .top : .center, spacing: 10) {
            leadingVisual
                .padding(.top, item.isMultiline ? 2 : 0)

            VStack(alignment: .leading, spacing: 4) {
                if item.isMultiline {
                    multilinePreviewBlock
                } else {
                    singleLinePreviewBlock
                }

                metadataRow
            }

            if isHoveringRow {
                HStack(spacing: 4) {
                    if item.kind != .image && item.kind != .file {
                        rowActionButton(icon: "textformat.abc", help: "Copy as Plain Text", action: {
                            dismissHoverPreviewImmediately()
                            onCopyPlain()
                        })
                    }
                    rowActionButton(icon: "eye", help: "Inspect Full Content", action: {
                        dismissHoverPreviewImmediately()
                        onInspect()
                    })
                    rowActionButton(
                        icon: item.isPinned ? "pin.slash.fill" : "pin",
                        help: item.isPinned ? "Unpin" : "Pin",
                        action: onTogglePin
                    )
                    rowActionButton(icon: "trash", help: "Delete", destructive: true, action: {
                        dismissHoverPreviewImmediately()
                        onDelete()
                    })
                }
                .transition(.opacity)
            } else if index < 9 {
                Text("⌘\(index + 1)")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundColor(palette.tertiaryText)
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 2)
                    .background(
                        Capsule()
                            .fill(palette.isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.05))
                    )
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            ZStack {
                shape.fill(
                    isSelected
                        ? palette.cardSelectedTint
                        : (isHoveringRow ? palette.cardHoverBackground : palette.cardBackground)
                )

                // Subtle Aqua top gloss hairline on hovered/selected cards
                if isSelected || isHoveringRow {
                    VStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(palette.isDark ? 0.14 : 0.65), Color.clear],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: 16)
                        Spacer(minLength: 0)
                    }
                    .clipShape(shape)
                }

                shape.strokeBorder(
                    isSelected ? palette.accentSolid.opacity(0.75) : palette.cardBorder,
                    lineWidth: isSelected ? 1.15 : 0.75
                )
            }
        )
        .shadow(
            color: isSelected
                ? palette.gelGlow.opacity(0.6)
                : Color.black.opacity(palette.isDark ? 0.20 : 0.05),
            radius: isSelected ? 3 : 1.5,
            x: 0,
            y: 1
        )
        .contentShape(shape)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHoveringRow = hovering
            }
            handleRowHoverChange(hovering)
        }
        .onTapGesture {
            dismissHoverPreviewImmediately()
            onSelect()
        }
        .onDisappear {
            dismissHoverPreviewImmediately()
        }
        .popover(isPresented: $showHoverPreview, arrowEdge: .trailing) {
            AquaHoverDetailView(
                item: item,
                palette: palette,
                onCopy: {
                    dismissHoverPreviewImmediately()
                    onSelect()
                },
                onCopyPlain: {
                    dismissHoverPreviewImmediately()
                    onCopyPlain()
                },
                onOpenInspector: {
                    dismissHoverPreviewImmediately()
                    onInspect()
                },
                onHoverChange: { hoveringPreview in
                    isHoveringPreview = hoveringPreview
                    if !hoveringPreview {
                        scheduleDismissIfUnfocused()
                    } else {
                        hoverWorkItem?.cancel()
                    }
                }
            )
        }
        .contextMenu {
            Button("Copy to Clipboard") { onSelect() }
            if item.kind != .image && item.kind != .file {
                Button("Copy as Plain Text") { onCopyPlain() }
            }
            Button("Inspect Details") { onInspect() }
            Divider()
            Button(item.isPinned ? "Unpin Item" : "Pin Item") { onTogglePin() }
            Button("Delete", role: .destructive) { onDelete() }
        }
    }

    // MARK: - Single-line vs Multiline Content Preview

    private var singleLinePreviewBlock: some View {
        HStack(spacing: 5) {
            if item.isPinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundColor(palette.accentSolid)
            }

            Text(item.previewTitle)
                .font(
                    item.kind == .code
                        ? .system(size: 11.5, weight: .medium, design: .monospaced)
                        : .system(size: 12.5, weight: .medium)
                )
                .foregroundColor(palette.primaryText)
                .lineLimit(2)
                .truncationMode(.tail)
        }
    }

    private var multilinePreviewBlock: some View {
        let lines = item.previewLines
        let extraLines = max(0, item.lineCount - lines.count)
        let lineFont: Font = item.kind == .code
            ? .system(size: 11, weight: .medium, design: .monospaced)
            : .system(size: 12, weight: .medium)

        return HStack(alignment: .top, spacing: 7) {
            // Vertical Aqua gel accent rail clearly marking multiline clips
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [palette.gelTop, palette.gelBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 2.5)
                .padding(.vertical, 1)

            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(lines.enumerated()), id: \.offset) { idx, line in
                    HStack(spacing: 4) {
                        if idx == 0 && item.isPinned {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(palette.accentSolid)
                        }
                        Text(line)
                            .font(lineFont)
                            .foregroundColor(idx == 0 ? palette.primaryText : palette.primaryText.opacity(0.82))
                            .lineLimit(1)
                            .truncationMode(.tail)

                        if idx < lines.count - 1 || extraLines > 0 {
                            Text("↵")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundColor(palette.tertiaryText)
                        }
                    }
                }

                if extraLines > 0 {
                    Text("+ \(extraLines) more line\(extraLines == 1 ? "" : "s") · hover to preview")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundColor(palette.accentSolid.opacity(0.90))
                        .padding(.top, 1)
                }
            }
        }
    }

    private var metadataRow: some View {
        HStack(spacing: 5) {
            Text(item.kind.displayName)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundColor(palette.accentSolid)
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .background(
                    Capsule().fill(palette.accentSolid.opacity(palette.isDark ? 0.18 : 0.11))
                )

            if item.isMultiline {
                HStack(spacing: 2.5) {
                    Image(systemName: "text.alignleft")
                        .font(.system(size: 8.5, weight: .bold))
                    Text("\(item.lineCount) lines")
                        .font(.system(size: 9.5, weight: .semibold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 5.5)
                .padding(.vertical, 1)
                .background(
                    Capsule().fill(
                        LinearGradient(
                            colors: [palette.gelTop, palette.gelMid],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                )
            }

            if !item.metadataSubtitle.isEmpty {
                Text(item.metadataSubtitle)
                    .font(.system(size: 10.5))
                    .foregroundColor(palette.secondaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Text(Self.relativeFormatter.localizedString(for: item.updatedAt, relativeTo: Date()))
                .font(.system(size: 10))
                .foregroundColor(palette.tertiaryText)
                .lineLimit(1)
        }
    }

    // MARK: - Hover Preview Scheduling

    private func handleRowHoverChange(_ hovering: Bool) {
        hoverWorkItem?.cancel()
        if hovering {
            let work = DispatchWorkItem {
                if isHoveringRow {
                    showHoverPreview = true
                }
            }
            hoverWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.42, execute: work)
        } else {
            scheduleDismissIfUnfocused()
        }
    }

    private func scheduleDismissIfUnfocused() {
        hoverWorkItem?.cancel()
        let work = DispatchWorkItem {
            if !isHoveringRow && !isHoveringPreview {
                showHoverPreview = false
            }
        }
        hoverWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: work)
    }

    private func dismissHoverPreviewImmediately() {
        hoverWorkItem?.cancel()
        hoverWorkItem = nil
        isHoveringRow = false
        isHoveringPreview = false
        showHoverPreview = false
    }

    // MARK: - Leading Visual

    @ViewBuilder
    private var leadingVisual: some View {
        switch item.kind {
        case .color:
            let swatchColor = item.hexColor.flatMap { Color(hexString: $0) } ?? palette.accentSolid
            ZStack {
                Circle().fill(swatchColor)
                Ellipse()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.78), Color.clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 20, height: 11)
                    .offset(y: -7)
                Circle().strokeBorder(Color.black.opacity(0.22), lineWidth: 0.8)
            }
            .frame(width: 34, height: 34)
            .shadow(color: swatchColor.opacity(0.35), radius: 2, x: 0, y: 1)

        case .image:
            if let data = item.imageData, let nsImage = NSImage(data: data) {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 38, height: 34)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(palette.wellBorder, lineWidth: 0.8)
                    )
            } else {
                kindOrb(symbol: "photo")
            }

        default:
            if let appIcon = AppIconCache.shared.icon(forBundleID: item.sourceAppBundleID) {
                ZStack(alignment: .bottomTrailing) {
                    Image(nsImage: appIcon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 30, height: 30)
                    Image(systemName: item.isMultiline ? "text.alignleft" : item.kind.symbolName)
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundColor(.white)
                        .padding(3)
                        .background(
                            Circle().fill(
                                LinearGradient(
                                    colors: [palette.gelTop, palette.gelBottom],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        )
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.5), lineWidth: 0.6))
                        .offset(x: 3, y: 3)
                }
                .frame(width: 34, height: 34)
            } else {
                kindOrb(symbol: item.isMultiline ? "text.alignleft" : item.kind.symbolName)
            }
        }
    }

    private func kindOrb(symbol: String) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [palette.neutralTop, palette.neutralMid, palette.neutralBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(palette.neutralBorder, lineWidth: 0.8)
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(palette.accentSolid)
        }
        .frame(width: 34, height: 34)
    }

    private func rowActionButton(
        icon: String,
        help: String,
        destructive: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(destructive ? Color.red.opacity(0.88) : palette.primaryText)
                .frame(width: 22, height: 22)
                .background(
                    Circle().fill(
                        LinearGradient(
                            colors: [palette.neutralTop, palette.neutralMid],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                )
                .overlay(Circle().strokeBorder(palette.neutralBorder, lineWidth: 0.7))
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

// MARK: - Aqua Hover Quick-Preview Popover

struct AquaHoverDetailView: View {
    let item: ClipboardItem
    let palette: AquaPalette
    let onCopy: () -> Void
    let onCopyPlain: () -> Void
    let onOpenInspector: () -> Void
    let onHoverChange: (Bool) -> Void

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        ZStack {
            AquaPinstripeBackground(palette: palette, showPinstripes: true)

            VStack(spacing: 0) {
                // Mini Aqua Chrome Header
                AquaChromeBar(palette: palette, edge: .top) {
                    HStack(spacing: 6) {
                        AquaBadge(
                            text: item.kind.displayName,
                            icon: item.kind.symbolName,
                            palette: palette,
                            tinted: true
                        )
                        if item.isMultiline {
                            AquaBadge(
                                text: "\(item.lineCount) lines",
                                icon: "text.alignleft",
                                palette: palette,
                                tinted: false
                            )
                        }
                        if let app = item.sourceAppName, !app.isEmpty {
                            Text(app)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(palette.primaryText)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text("\(item.characterCount) chars")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(palette.secondaryText)
                            .opacity(item.kind == .image || item.kind == .file ? 0 : 1)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                }

                // Detailed Content Well
                AquaWell(palette: palette, cornerRadius: 9, padding: 10) {
                    detailBody
                }
                .padding(10)

                // Mini Aqua Footer Bar
                AquaChromeBar(palette: palette, edge: .bottom) {
                    HStack(spacing: 6) {
                        Text(Self.dateFormatter.string(from: item.updatedAt))
                            .font(.system(size: 10))
                            .foregroundColor(palette.secondaryText)

                        Spacer()

                        Button("Copy", action: onCopy)
                            .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .gel, compact: true))

                        if item.kind != .image && item.kind != .file {
                            Button("Plain", action: onCopyPlain)
                                .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .neutral, compact: true))
                        }

                        Button {
                            onOpenInspector()
                        } label: {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 9.5, weight: .bold))
                        }
                        .buttonStyle(AquaGelButtonStyle(palette: palette, variant: .neutral, compact: true))
                        .help("Open Full Inspector")
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                }
            }
        }
        .frame(width: 360)
        .frame(minHeight: 150, maxHeight: 360)
        .preferredColorScheme(palette.isDark ? .dark : .light)
        .onHover { hovering in
            onHoverChange(hovering)
        }
    }

    @ViewBuilder
    private var detailBody: some View {
        switch item.kind {
        case .image:
            VStack(spacing: 8) {
                if let data = item.imageData, let nsImage = NSImage(data: data) {
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: 320, maxHeight: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(palette.wellBorder, lineWidth: 0.8)
                        )
                }
                HStack(spacing: 8) {
                    if let w = item.imageWidth, let h = item.imageHeight {
                        AquaBadge(text: "\(w) × \(h) px", palette: palette)
                    }
                    if let bytes = item.imageData?.count {
                        AquaBadge(
                            text: ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file),
                            palette: palette
                        )
                    }
                }
            }
            .frame(maxWidth: .infinity)

        case .color:
            let hex = item.hexColor ?? "#000000"
            let swatch = Color(hexString: hex) ?? palette.accentSolid
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(swatch)
                    Ellipse()
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.75), Color.clear],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 34, height: 18)
                        .offset(y: -12)
                    Circle().strokeBorder(Color.black.opacity(0.25), lineWidth: 1)
                }
                .frame(width: 58, height: 58)
                .shadow(color: swatch.opacity(0.4), radius: 5, y: 2)

                VStack(alignment: .leading, spacing: 4) {
                    Text(hex)
                        .font(.system(size: 18, weight: .bold, design: .monospaced))
                        .foregroundColor(palette.primaryText)
                        .textSelection(.enabled)
                    if let rgb = rgbString(fromHex: hex) {
                        Text(rgb)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundColor(palette.secondaryText)
                            .textSelection(.enabled)
                    }
                }
                Spacer()
            }
            .padding(.vertical, 6)

        case .file:
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(item.fileURLs, id: \.self) { path in
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "doc.fill")
                                .font(.system(size: 11))
                                .foregroundColor(palette.accentSolid)
                                .padding(.top, 2)
                            Text(path)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(palette.primaryText)
                                .textSelection(.enabled)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 220)

        default:
            ScrollView {
                if item.isMultiline {
                    let allLines = item.normalizedLines
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(allLines.prefix(200).enumerated()), id: \.offset) { idx, line in
                            HStack(alignment: .top, spacing: 8) {
                                Text("\(idx + 1)")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(palette.tertiaryText)
                                    .frame(width: 24, alignment: .trailing)
                                Text(line.isEmpty ? " " : line)
                                    .font(
                                        item.kind == .code
                                            ? .system(size: 11, design: .monospaced)
                                            : .system(size: 12)
                                    )
                                    .foregroundColor(palette.primaryText)
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        if allLines.count > 200 {
                            Text("… \(allLines.count - 200) more lines (open Full Inspector to view all)")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundColor(palette.secondaryText)
                                .padding(.top, 4)
                        }
                    }
                } else {
                    Text(item.plainText ?? "")
                        .font(
                            item.kind == .code || item.kind == .link
                                ? .system(size: 11.5, design: .monospaced)
                                : .system(size: 12.5)
                        )
                        .foregroundColor(palette.primaryText)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(maxHeight: 230)
        }
    }

    private func rgbString(fromHex hex: String) -> String? {
        let clean = hex.replacingOccurrences(of: "#", with: "")
        guard clean.count == 6, let val = UInt64(clean, radix: 16) else { return nil }
        let r = (val >> 16) & 0xFF
        let g = (val >> 8) & 0xFF
        let b = val & 0xFF
        return "rgb(\(r), \(g), \(b))"
    }
}
