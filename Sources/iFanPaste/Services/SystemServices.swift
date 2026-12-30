import Foundation
import LocalAuthentication
import ServiceManagement

enum BiometricAuthManager {
    static func authenticate(reason: String) async -> Bool {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            return true
        }
        return await withCheckedContinuation { continuation in
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, _ in
                continuation.resume(returning: success)
            }
        }
    }
}

enum LaunchAtLoginManager {
    private static var launchAgentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/com.ifanpaste.app.plist")
    }

    static var isEnabled: Bool {
        if #available(macOS 13.0, *) {
            return SMAppService.mainApp.status == .enabled
        }
        return FileManager.default.fileExists(atPath: launchAgentURL.path)
    }

    static func setEnabled(_ enabled: Bool) -> String? {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
                return nil
            } catch {
                return error.localizedDescription
            }
        }

        // Fallback for macOS 12 (Monterey): manage a per-user LaunchAgent plist.
        let fm = FileManager.default
        let url = launchAgentURL
        do {
            if enabled {
                guard let executablePath = Bundle.main.executablePath else {
                    return "Unable to locate application executable."
                }
                let dir = url.deletingLastPathComponent()
                if !fm.fileExists(atPath: dir.path) {
                    try fm.createDirectory(at: dir, withIntermediateDirectories: true)
                }
                let plist: [String: Any] = [
                    "Label": "com.ifanpaste.app",
                    "ProgramArguments": [executablePath],
                    "RunAtLoad": true,
                    "KeepAlive": false
                ]
                let data = try PropertyListSerialization.data(
                    fromPropertyList: plist,
                    format: .xml,
                    options: 0
                )
                try data.write(to: url, options: [.atomic])
            } else if fm.fileExists(atPath: url.path) {
                try fm.removeItem(at: url)
            }
            return nil
        } catch {
            return error.localizedDescription
        }
    }
}
