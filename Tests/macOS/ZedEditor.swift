import AppKit
import ApplicationServices
import Carbon

// Send test shortcuts only to the Zed instance launched on the disposable CI Mac.
@main
struct ZedEditor {
    static func main() throws {
        let env = ProcessInfo.processInfo.environment
        guard env["RUNNER_ENVIRONMENT"] == "github-hosted", let tmp = env["RUNNER_TEMP"] else { return }
        _ = NSApplication.shared
        guard AXIsProcessTrusted(), CGPreflightPostEventAccess() else {
            throw DictationError("The runner needs Accessibility and keyboard event access.")
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tmp + "/Zed.app/Contents/MacOS/zed")
        process.arguments = ["--user-data-dir", tmp + "/zed-profile", tmp + "/sample.txt"]
        try process.run()
        defer { if process.isRunning { process.terminate() } }
        let pid = process.processIdentifier
        let app = AXUIElementCreateApplication(pid)
        func read(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
            var result: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, key as CFString, &result) == .success else { return nil }
            return result
        }
        func wait(_ seconds: Double) {
            RunLoop.current.run(until: Date().addingTimeInterval(seconds))
        }
        func key(_ code: Int, flags: CGEventFlags = .maskCommand) throws {
            guard process.isRunning, NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else {
                throw DictationError("Lost Zed focus.")
            }
            for pressed in [true, false] {
                let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: pressed)!
                event.flags = flags
                event.postToPid(pid)
            }
            wait(0.35)
        }
        func capture() throws -> TextTarget {
            guard process.isRunning, NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
                  let target = try TextTarget.focused(), target.policy == .guardedPaste else {
                throw DictationError("Zed editor not recognized.")
            }
            return target
        }
        let board = NSPasteboard.general
        func verify(_ text: String) throws {
            wait(1.25)
            board.clearContents()
            try key(kVK_ANSI_A)
            try key(kVK_ANSI_C)
            guard board.string(forType: .string) == text else {
                throw DictationError("Zed content did not match the expected text.")
            }
        }

        let until = Date().addingTimeInterval(30)
        while process.isRunning && Date() < until {
            wait(0.2)
            if NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
               read(app, kAXFocusedWindowAttribute) != nil { break }
            NSRunningApplication(processIdentifier: pid)?.activate(options: [])
        }
        wait(3.5)
        try key(kVK_ANSI_N)
        wait(2.0)
        let blank = try capture()
        guard blank.insert("disabled", allowPaste: false) == .recover else {
            throw DictationError("Zed ignored disabled paste.")
        }
        let english = "Hello from Porgu."
        guard blank.insert(english, allowPaste: true) == .pasted else {
            throw DictationError("Zed refused the first paste.")
        }
        try verify(english)
        print("Zed untitled buffer passed English insertion and disabled paste checks.")
        fflush(stdout)

        // The verification above leaves the text selected.
        let selected = try capture()
        let persian = "سلام، من می‌روم."
        guard selected.insert(persian, allowPaste: true) == .pasted else {
            throw DictationError("Zed refused replacement.")
        }
        try verify(persian)
        print("Zed editor passed Persian selection replacement.")
        fflush(stdout)

        // PID-targeted events bypass session counters. Simulate a cursor move
        // through the normal session on this disposable desktop.
        let beforeMove = try capture()
        for pressed in [true, false] {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_LeftArrow), keyDown: pressed)!
            event.flags = []
            event.post(tap: .cghidEventTap)
        }
        wait(0.4)
        guard beforeMove.insert("stale", allowPaste: true) == .recover else {
            throw DictationError("Zed ignored cursor movement.")
        }
        try verify(persian)
        print("Zed editor passed intervening keyboard input check.")
        fflush(stdout)

        let firstWindow = try capture()
        try key(kVK_ANSI_N, flags: [.maskCommand, .maskShift])
        wait(1.5)
        try key(kVK_ANSI_N)
        wait(1)
        let secondWindow = try capture()
        guard firstWindow.insert("stale", allowPaste: true) == .recover,
              secondWindow.insert(persian, allowPaste: true) == .pasted else {
            throw DictationError("Zed window change was not handled correctly.")
        }
        try verify(persian)
        print("Zed passed window change and untitled insertion in a new window.")
    }
}
