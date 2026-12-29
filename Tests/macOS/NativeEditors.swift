import AppKit
import ApplicationServices
import Carbon

// Only check isolated system apps on the disposable macOS runner. Never send Return.
@main
struct NativeEditors {
    static func main() throws {
        guard ProcessInfo.processInfo.environment["RUNNER_ENVIRONMENT"] == "github-hosted" else { return }
        _ = NSApplication.shared
        try check(name: "TextEdit", path: "/System/Applications/TextEdit.app", direct: true)
        try check(name: "Terminal", path: "/System/Applications/Utilities/Terminal.app", direct: false)
    }

    static func check(name: String, path: String, direct: Bool) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path + "/Contents/MacOS/" + name)
        try process.run()
        defer { if process.isRunning { process.terminate() } }
        let pid = process.processIdentifier
        let root = AXUIElementCreateApplication(pid)
        func wait(_ seconds: Double) {
            RunLoop.current.run(until: Date().addingTimeInterval(seconds))
        }
        func read(_ item: AXUIElement, _ key: String) -> CFTypeRef? {
            var result: CFTypeRef?
            guard AXUIElementCopyAttributeValue(item, key as CFString, &result) == .success else { return nil }
            return result
        }
        func focused() -> Bool {
            process.isRunning && NSWorkspace.shared.frontmostApplication?.processIdentifier == pid
        }
        let until = Date().addingTimeInterval(15)
        while process.isRunning && Date() < until {
            wait(0.2)
            if focused() && read(root, kAXFocusedWindowAttribute) != nil { break }
            NSRunningApplication(processIdentifier: pid)?.activate(options: [])
        }
        wait(1)
        if direct {
            // Dismiss the Open panel and start with an empty document.
            for code in [kVK_Escape, kVK_ANSI_N] {
                guard focused() else { throw DictationError("Lost TextEdit focus") }
                for down in [true, false] {
                    let key = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: down)!
                    key.flags = code == kVK_Escape ? [] : .maskCommand
                    key.postToPid(pid)
                }
                wait(0.6)
            }
        }
        guard focused(), let raw = read(root, kAXFocusedUIElementAttribute),
              CFGetTypeID(raw) == AXUIElementGetTypeID() else { throw DictationError("Missing \(name) focus") }
        let field = raw as! AXUIElement
        let role = read(field, kAXRoleAttribute) as? String ?? "-"
        guard let target = try TextTarget.focused() else {
            throw DictationError("\(name) \(role) not recognized")
        }
        print("\(name) role \(role), policy \(target.policy)")
        fflush(stdout)
        let text = direct ? "Porgu سلام، من می‌روم." : "PorguSampleText"
        let board = NSPasteboard.general
        board.clearContents()
        board.setString("original", forType: .string)
        let stamp = board.changeCount
        guard focused(), target.insert(text, allowPaste: true) == (direct ? .written : .pasted) else {
            throw DictationError("\(name) insertion refused")
        }
        wait(1.3)
        guard (read(field, kAXValueAttribute) as? String)?.contains(text) == true,
              board.string(forType: .string) == "original", !direct || board.changeCount == stamp else {
            throw DictationError("\(name) text or clipboard mismatch")
        }
        print("\(name) passed insertion and clipboard checks.")
        fflush(stdout)
    }
}
