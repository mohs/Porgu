import AppKit
import ApplicationServices

// Only target our own child process and the local fixture in its fresh profile.
@main
struct ExternalEditors {
    static func main() throws {
        let env = ProcessInfo.processInfo.environment
        guard env["RUNNER_ENVIRONMENT"] == "github-hosted", let tmp = env["RUNNER_TEMP"] else { return }
        _ = NSApplication.shared
        guard AXIsProcessTrusted(), CGPreflightPostEventAccess() else {
            throw DictationError("The runner does not have Accessibility and keyboard event access.")
        }
        let test = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("Tests/macOS")
        try check("Chrome", path: "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
                  arguments: ["--no-first-run", "--no-default-browser-check", "--disable-background-networking",
                              "--disable-sync", "--user-data-dir=\(tmp)/chrome-profile",
                              "--app=" + test.appendingPathComponent("Editor.html").absoluteString])
        try check("Electron", path: tmp + "/electron/Electron.app/Contents/MacOS/Electron",
                  arguments: [test.appendingPathComponent("Electron.cjs").path, "--user-data-dir=\(tmp)/electron-profile"])
    }

    static func check(_ name: String, path: String, arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        try process.run()
        defer { if process.isRunning { process.terminate() } }
        let pid = process.processIdentifier
        let app = AXUIElementCreateApplication(pid)
        func attribute(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
            var result: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, key as CFString, &result) == .success else { return nil }
            return result
        }
        func waitFor(_ stage: String) throws {
            let until = Date().addingTimeInterval(20)
            var title = ""
            while process.isRunning && Date() < until {
                RunLoop.current.run(until: Date().addingTimeInterval(0.1))
                guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else {
                    NSRunningApplication(processIdentifier: pid)?.activate(options: [])
                    continue
                }
                _ = attribute(app, kAXRoleAttribute)
                guard let window = attribute(app, kAXFocusedWindowAttribute),
                      CFGetTypeID(window) == AXUIElementGetTypeID() else { continue }
                title = attribute(window as! AXUIElement, kAXTitleAttribute) as? String ?? ""
                if title.contains("Porgu " + stage) { return }
                if title.contains("Porgu unexpected edit") { break }
            }
            throw DictationError("\(name) did not reach \(stage), last title: \(title)")
        }
        var previous: TextTarget?
        for (field, text) in [("plain", "Hello from Porgu"), ("chat", "سلام، من می‌روم.")] {
            try waitFor("ready " + field)
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
            guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
                  let target = try TextTarget.focused(), target.policy == .paste else {
                throw DictationError("\(name) \(field) not recognized")
            }
            if let previous {
                guard previous.insert("stale", allowPaste: true) == .recover else {
                    throw DictationError("Stale target accepted in \(name)")
                }
            }
            previous = target
            RunLoop.current.run(until: Date().addingTimeInterval(0.4))
            guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
                  target.insert(text, allowPaste: true) == .pasted else {
                throw DictationError("\(name) \(field) not sent")
            }
        }
        try waitFor("ready password")
        RunLoop.current.run(until: Date().addingTimeInterval(0.4))
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
              (try? TextTarget.focused()) == nil else {
            throw DictationError("Password field not blocked by \(name)")
        }
        PasteBridge.restore()
        print("\(name) passed English textarea, Persian contenteditable, focus change and password checks.")
    }
}
