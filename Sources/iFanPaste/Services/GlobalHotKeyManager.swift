import Carbon
import Foundation

final class GlobalHotKeyManager: @unchecked Sendable {
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private var callback: (@MainActor @Sendable () -> Void)?

    private static let signature: OSType = 0x49465054 // 'IFPT'

    deinit {
        unregister()
    }

    func register(keyCode: UInt32, modifiers: UInt32, onTrigger: @escaping @MainActor @Sendable () -> Void) {
        unregister()
        self.callback = onTrigger

        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData in
                guard let userData else { return noErr }
                let manager = Unmanaged<GlobalHotKeyManager>.fromOpaque(userData).takeUnretainedValue()
                Task { @MainActor in
                    manager.callback?()
                }
                return noErr
            },
            1,
            &eventSpec,
            selfPtr,
            &eventHandlerRef
        )
        guard handlerStatus == noErr else { return }

        let hotKeyID = EventHotKeyID(signature: Self.signature, id: 1)
        RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
    }

    func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
    }

    static func displayString(keyCode: UInt32, modifiers: UInt32) -> String {
        var result = ""
        if modifiers & UInt32(controlKey) != 0 { result += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { result += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { result += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { result += "⌘" }
        result += keyName(for: keyCode)
        return result
    }

    static let presetShortcuts: [(label: String, keyCode: UInt32, modifiers: UInt32)] = [
        ("⌘⇧V", 9, UInt32(cmdKey | shiftKey)),
        ("⌥⌘V", 9, UInt32(optionKey | cmdKey)),
        ("⌃⇧V", 9, UInt32(controlKey | shiftKey)),
        ("⌘⇧C", 8, UInt32(cmdKey | shiftKey)),
        ("⌥⇧Space", 49, UInt32(optionKey | shiftKey))
    ]

    private static func keyName(for code: UInt32) -> String {
        switch code {
        case 8: return "C"
        case 9: return "V"
        case 49: return "Space"
        default: return "V"
        }
    }
}
