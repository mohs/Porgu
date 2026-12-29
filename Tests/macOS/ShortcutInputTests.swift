import AppKit
import Carbon

// Exercise the actual local recorder and event-tap handler without installing
// a global listener, posting to other apps or requesting microphone access.
@main
@MainActor
struct ShortcutInputTests {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        Task { @MainActor in
            await run()
            exit(0)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 15) { exit(2) }
        app.run()
    }

    static func event(_ type: CGEventType, _ key: Int, _ flags: UInt64 = 0) -> CGEvent {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(key), keyDown: type != .keyUp)!
        event.type = type
        event.flags = CGEventFlags(rawValue: flags)
        return event
    }

    static func run() async {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 150),
                              styleMask: .titled, backing: .buffered, defer: false)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        defer { window.orderOut(nil) }
        for _ in 0..<40 where !NSApp.isActive { try? await Task.sleep(nanoseconds: 50_000_000) }
        precondition(NSApp.isActive)
        let control = event(.flagsChanged, kVK_Control, 0x40001)
        let controlUp = event(.flagsChanged, kVK_Control)
        let space = event(.keyDown, kVK_Space, 0x40001)
        let spaceUp = event(.keyUp, kVK_Space)
        let capture = ShortcutCapture()
        var cancelled = false
        capture.start { cancelled = true }
        let listener = Hotkey()
        listener.key = HoldShortcut(.leftControl)
        var actions: [ShortcutState.Action] = []
        listener.perform = { actions.append($0) }
        listener.paused = true
        for input in [control, space, controlUp, spaceUp] {
            precondition(!listener.handle(input.type, input))
            NSApp.sendEvent(NSEvent(cgEvent: input)!)
        }
        precondition(capture.recorder.canSave)
        let shortcut = capture.recorder.preview!
        precondition(shortcut.spokenTitle == "Left Control + Space")
        precondition(shortcut.title == "L⌃ + Space")
        NSApp.sendEvent(NSEvent(cgEvent: event(.keyDown, kVK_Escape))!)
        precondition(cancelled)
        capture.stop()
        precondition(HoldShortcut(modifiers: 0, keyCode: kVK_F8)!.title == "F8")
        precondition(!HoldShortcut(modifiers: 0, keyCode: kVK_ANSI_A)!.title.hasPrefix("Key "))
        listener.key = shortcut
        listener.paused = false
        precondition(!listener.handle(.flagsChanged, control))
        precondition(listener.handle(.keyDown, space))
        precondition(!listener.handle(.flagsChanged, controlUp))
        precondition(listener.handle(.keyUp, spaceUp))
        try? await Task.sleep(nanoseconds: 50_000_000)
        precondition(actions == [.begin, .end])
        actions.removeAll()
        listener.key = HoldShortcut(.leftShift)
        let shift = event(.flagsChanged, kVK_Shift, 0x20002)
        let shiftUp = event(.flagsChanged, kVK_Shift)
        precondition(!listener.handle(.flagsChanged, shift))
        precondition(!listener.handle(.keyDown, event(.keyDown, kVK_ANSI_A, 0x20002)))
        precondition(!listener.handle(.flagsChanged, shiftUp))
        try? await Task.sleep(nanoseconds: 200_000_000)
        precondition(actions.isEmpty)
        precondition(!listener.handle(.flagsChanged, shift))
        try? await Task.sleep(nanoseconds: 250_000_000)
        precondition(actions == [.begin])
        precondition(!listener.handle(.flagsChanged, shiftUp))
        try? await Task.sleep(nanoseconds: 50_000_000)
        precondition(actions == [.begin, .end])
        print("AppKit shortcut capture, preview, Escape, key handling and Shift typing passed.")
    }
}
