import AppKit
import Carbon

extension HoldShortcut {
    var title: String {
        if let preset { return preset.rawValue }
        let parts = HoldModifier.allCases.filter { modifiers & $0.binding.mask != 0 }.map {
            String($0.rawValue.prefix(1)) + $0.binding.glyph
        }
        return (parts + [keyCode.map(Self.keyName)].compactMap { $0 }).joined(separator: " + ")
    }

    var spokenTitle: String {
        let parts = HoldModifier.allCases.filter { modifiers & $0.binding.mask != 0 }.map(\.rawValue)
        return (parts + [keyCode.map(Self.keyName)].compactMap { $0 }).joined(separator: " + ")
    }

    private static let specialKeys: [Int: String] = [
        36: "Return", 48: "Tab", 49: "Space", 51: "Delete", 71: "Clear", 76: "Enter",
        114: "Help", 115: "Home", 116: "Page Up", 117: "Forward Delete", 119: "End",
        121: "Page Down", 123: "←", 124: "→", 125: "↓", 126: "↑"
    ]
    private static let functionKeys = [122, 120, 99, 118, 96, 97, 98, 100, 101, 109,
                                       103, 111, 105, 107, 113, 106, 64, 79, 80, 90]

    // Resolve the physical key using the Mac's keyboard layout. Only the code
    // and modifier bits are saved, so switching text input languages is safe.
    private static func keyName(_ code: Int) -> String {
        if let special = specialKeys[code] { return special }
        if let index = functionKeys.firstIndex(of: code) { return "F\(index + 1)" }
        let fallback = "Key \(code)"
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let data = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return fallback }
        let layout = Unmanaged<CFData>.fromOpaque(data).takeUnretainedValue()
        guard let bytes = CFDataGetBytePtr(layout) else { return fallback }
        let pointer = UnsafeRawPointer(bytes).assumingMemoryBound(to: UCKeyboardLayout.self)
        var deadKey: UInt32 = 0
        var count = 0
        var buffer = [UniChar](repeating: 0, count: 8)
        let status = UCKeyTranslate(pointer, UInt16(code), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                                    OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKey, buffer.count, &count, &buffer)
        guard status == noErr, count > 0 else { return fallback }
        let name = String(decoding: buffer.prefix(count), as: UTF16.self).uppercased()
        return (65...92).contains(code) ? "Keypad \(name)" : name
    }
}

// Local to the Settings sheet. Never capture a key in another application.
@MainActor
final class ShortcutCapture: ObservableObject, Identifiable {
    @Published private(set) var recorder = ShortcutRecorder()
    private var monitor: Any?

    func start(cancel: @escaping () -> Void) {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] event in
            guard let self, NSApp.isActive else { return event }
            if event.keyCode == 53 {
                if event.type == .keyDown { cancel() }
                return nil
            }
            let kind: ShortcutEvent.Kind = event.type == .flagsChanged ? .flags : event.type == .keyDown ? .down : .up
            self.recorder.receive(ShortcutEvent(kind, Int(event.keyCode), flags: UInt64(event.modifierFlags.rawValue),
                                                repeatKey: event.type == .keyDown && event.isARepeat))
            return nil
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}
