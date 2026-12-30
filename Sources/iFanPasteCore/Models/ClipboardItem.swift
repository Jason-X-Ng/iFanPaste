import CryptoKit
import Foundation

public enum ClipboardKind: String, Codable, CaseIterable, Sendable {
    case text
    case richText
    case link
    case code
    case color
    case image
    case file

    public var displayName: String {
        switch self {
        case .text: return "Text"
        case .richText: return "Rich Text"
        case .link: return "Link"
        case .code: return "Code"
        case .color: return "Color"
        case .image: return "Image"
        case .file: return "File"
        }
    }

    public var symbolName: String {
        switch self {
        case .text: return "doc.plaintext"
        case .richText: return "doc.richtext"
        case .link: return "link"
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .color: return "paintpalette"
        case .image: return "photo"
        case .file: return "doc"
        }
    }
}

public struct ClipboardItem: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var id: UUID
    public var contentHash: String
    public var kind: ClipboardKind
    public var plainText: String?
    public var rtfData: Data?
    public var imageData: Data?
    public var imageWidth: Int?
    public var imageHeight: Int?
    public var fileURLs: [String]
    public var sourceAppName: String?
    public var sourceAppBundleID: String?
    public var createdAt: Date
    public var updatedAt: Date
    public var isPinned: Bool
    public var isDeleted: Bool
    public var hexColor: String?

    public init(
        id: UUID = UUID(),
        contentHash: String,
        kind: ClipboardKind,
        plainText: String? = nil,
        rtfData: Data? = nil,
        imageData: Data? = nil,
        imageWidth: Int? = nil,
        imageHeight: Int? = nil,
        fileURLs: [String] = [],
        sourceAppName: String? = nil,
        sourceAppBundleID: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        isPinned: Bool = false,
        isDeleted: Bool = false,
        hexColor: String? = nil
    ) {
        self.id = id
        self.contentHash = contentHash
        self.kind = kind
        self.plainText = plainText
        self.rtfData = rtfData
        self.imageData = imageData
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
        self.fileURLs = fileURLs
        self.sourceAppName = sourceAppName
        self.sourceAppBundleID = sourceAppBundleID
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isPinned = isPinned
        self.isDeleted = isDeleted
        self.hexColor = hexColor
    }

    public var normalizedLines: [String] {
        guard let text = plainText else { return [] }
        let normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .trimmingCharacters(in: .newlines)
        guard !normalized.isEmpty else { return [] }
        return normalized.components(separatedBy: "\n")
    }

    public var lineCount: Int {
        switch kind {
        case .text, .richText, .code:
            return normalizedLines.count
        default:
            return 1
        }
    }

    public var isMultiline: Bool {
        lineCount > 1
    }

    /// Up to 3 lines preserved individually for clear multiline list rendering.
    public var previewLines: [String] {
        let nonEmpty = normalizedLines
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return Array(nonEmpty.prefix(3).map { String($0.prefix(120)) })
    }

    public var previewTitle: String {
        switch kind {
        case .image:
            if let w = imageWidth, let h = imageHeight {
                return "Image (\(w) × \(h))"
            }
            return "Image"
        case .file:
            if fileURLs.count == 1, let first = fileURLs.first {
                return URL(fileURLWithPath: first).lastPathComponent
            }
            return "\(fileURLs.count) Files"
        case .color:
            return hexColor ?? plainText?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Color"
        default:
            let lines = previewLines
            if lines.isEmpty { return "Empty Snippet" }
            return lines.joined(separator: "\n")
        }
    }

    public var characterCount: Int {
        plainText?.count ?? 0
    }

    public var metadataSubtitle: String {
        var parts: [String] = []
        if let app = sourceAppName, !app.isEmpty {
            parts.append(app)
        }
        switch kind {
        case .image:
            if let bytes = imageData?.count {
                parts.append(ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file))
            }
        case .file:
            parts.append("\(fileURLs.count) item\(fileURLs.count == 1 ? "" : "s")")
        default:
            if let text = plainText {
                parts.append("\(text.count) chars")
            }
        }
        return parts.joined(separator: " • ")
    }

    public static func sha256Hex(for data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    public static func sha256Hex(for string: String) -> String {
        sha256Hex(for: Data(string.utf8))
    }
}

public enum ContentClassifier {
    private static let hexRegex = try! NSRegularExpression(
        pattern: #"^#?([0-9A-Fa-f]{6}|[0-9A-Fa-f]{3})$"#
    )

    public static func classifyText(_ rawText: String, hasRTF: Bool) -> (ClipboardKind, String?) {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)

        // 1. Hex color detection (requires leading '#' to avoid matching random 6-letter words like "facade")
        if trimmed.hasPrefix("#") {
            let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
            if hexRegex.firstMatch(in: trimmed, range: range) != nil {
                return (.color, normalizeHex(trimmed))
            }
        }

        // 2. Single-line URL detection
        if !trimmed.contains("\n"),
           !trimmed.contains(" "),
           let url = URL(string: trimmed),
           let scheme = url.scheme?.lowercased(),
           ["http", "https", "ftp", "ssh"].contains(scheme),
           url.host != nil {
            return (.link, nil)
        }

        // 3. Code snippet heuristic
        if looksLikeCode(trimmed) {
            return (.code, nil)
        }

        // 4. Rich text vs plain text
        if hasRTF {
            return (.richText, nil)
        }
        return (.text, nil)
    }

    public static func normalizeHex(_ raw: String) -> String {
        let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
            .uppercased()
        if clean.count == 3 {
            let expanded = clean.map { "\($0)\($0)" }.joined()
            return "#\(expanded)"
        }
        return "#\(clean)"
    }

    private static func looksLikeCode(_ text: String) -> Bool {
        let lines = text.components(separatedBy: .newlines)
        let codeSignals = [
            "func ", "class ", "struct ", "enum ", "import ", "let ", "var ",
            "const ", "function ", "return ", "=>", "def ", "async ", "await ",
            "public ", "private ", "#include", "SELECT ", "INSERT ", "CREATE TABLE",
            "#!/bin/", "curl ", "git ", "docker ", "npm ", "swift "
        ]
        var score = 0
        for signal in codeSignals where text.contains(signal) {
            score += 1
        }
        if lines.count >= 2 && (text.contains("{") && text.contains("}")) {
            score += 2
        }
        if lines.count >= 2 && text.contains(";\n") {
            score += 1
        }
        if lines.count >= 3 {
            let indented = lines.filter { $0.hasPrefix("    ") || $0.hasPrefix("\t") || $0.hasPrefix("  ") }.count
            if indented >= 2 { score += 1 }
        }
        return score >= 2
    }
}
