import AppKit
import WebKit

// Run on a dedicated GitHub-hosted macOS desktop only. No downloads, microphone,
// user documents, Accessibility permission changes or events to other processes.
@main
@MainActor
struct WebPasteTests {
    static func main() {
        guard ProcessInfo.processInfo.environment["RUNNER_ENVIRONMENT"] == "github-hosted" else { return }
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        let menu = NSMenu()
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        let parent = NSMenuItem()
        menu.addItem(parent)
        parent.submenu = edit
        app.mainMenu = menu
        Task { @MainActor in
            do {
                try await run()
                exit(0)
            } catch {
                print("Web paste test failed: \(error)")
                exit(1)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 30) { exit(2) }
        app.run()
    }

    static func run() async throws {
        let frame = NSRect(x: 0, y: 0, width: 500, height: 250)
        let window = NSWindow(contentRect: frame, styleMask: .titled, backing: .buffered, defer: false)
        let web = WKWebView(frame: frame)
        window.contentView = web
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        defer { window.orderOut(nil) }
        web.loadHTMLString("""
          <textarea id="plain">old</textarea><div id="chat" contenteditable="true">old</div>
          <script>
            window.edits = 0;
            document.addEventListener("input", () => ++window.edits);
            function selectEditor(id) {
              const field = document.getElementById(id);
              field.focus();
              if (id === 'plain') field.select();
              else getSelection().selectAllChildren(field);
              window.edits = 0;
            }
            function contents() {
              const field = document.activeElement;
              return field.value ?? field.textContent;
            }
          </script>
          """, baseURL: nil)
        for _ in 0..<80 {
            if (try? await web.evaluateJavaScript("typeof selectEditor")) as? String == "function" { break }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        let board = NSPasteboard.general
        let ownPID = ProcessInfo.processInfo.processIdentifier
        let canPost = CGPreflightPostEventAccess()
        print(canPost ? "Using PID-targeted keyboard events." : "Using the in-process AppKit paste action.")
        for (id, text) in [("plain", "This is a test."), ("chat", "سلام، من می‌روم.")] {
            window.makeFirstResponder(web)
            _ = try await web.evaluateJavaScript("selectEditor('\(id)')")
            try await Task.sleep(nanoseconds: 100_000_000)
            board.clearContents()
            board.setString("previous", forType: .string)
            let result = InsertionPolicy.paste.deliver(allowPaste: true, write: { fatalError("Unexpected AX write") }) {
                PasteBridge.paste(text, into: ownPID, restoreAfter: 1, recheck: { true }) { event, pid in
                    precondition(pid == ownPID && event.flags.contains(.maskCommand))
                    precondition(event.getIntegerValueField(.keyboardEventKeycode) == 9)
                    if canPost {
                        event.postToPid(pid)
                    } else if event.type == .keyDown {
                        // Hosted runners may lack global keyboard access. Exercise a real
                        // WebKit paste via the local responder chain in that case.
                        precondition(NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: nil))
                    }
                }
            }
            precondition(result == .pasted)
            try await Task.sleep(nanoseconds: 1_200_000_000)
            let actual = try await web.evaluateJavaScript("contents()") as? String
            let edits = try await web.evaluateJavaScript("window.edits") as? Int
            guard actual == text, edits == 1, board.string(forType: .string) == "previous" else {
                throw DictationError("Paste in \(id) produced \(actual ?? "nil") with \(edits ?? -1) edits")
            }
            let undo = try await web.evaluateJavaScript("document.execCommand('undo'); contents()") as? String
            guard undo == "old" else { throw DictationError("Undo failed in \(id)") }
            print("WebKit \(id) selection replacement, one input event, undo and clipboard restore passed.")
        }
        let changed = PasteBridge.paste("ignored", into: ownPID, restoreAfter: 1,
                                        recheck: { false }, post: { _, _ in fatalError("Focus changed") })
        precondition(!changed && board.string(forType: .string) == "previous")
        let sent = PasteBridge.paste("temporary", into: ownPID, restoreAfter: 1,
                                     recheck: { true }, post: { _, _ in })
        precondition(sent)
        board.clearContents()
        board.setString("new copy", forType: .string)
        PasteBridge.restore()
        precondition(board.string(forType: .string) == "new copy")
        print("Focus change and intervening copy checks passed.")
    }
}
