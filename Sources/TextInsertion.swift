import AppKit
import ApplicationServices
import Carbon

private func attribute(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else { return nil }
    return value
}
private func elementAttribute(_ element: AXUIElement, _ key: String) -> AXUIElement? {
    guard let value = attribute(element, key), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
    return (value as! AXUIElement)
}

struct TextTarget {
    private let pid: pid_t
    private let field: AXUIElement
    private let window: AXUIElement?
    private let selection: CFRange?
    private let editor: AXUIElement
    let policy: InsertionPolicy
    private let canvas: CanvasSnapshot?

    // Custom views can report the same window for the document, find box and other
    // panes. Compare aggregate counts only, never key values or click locations.
    private struct CanvasSnapshot: Equatable {
        let title: String
        let activity = [CGEventType.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown].map {
            CGEventSource.counterForEventType(.combinedSessionState, eventType: $0)
        }
    }

    private static func range(_ field: AXUIElement) -> CFRange? {
        guard let raw = attribute(field, kAXSelectedTextRangeAttribute),
              CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }
        var range = CFRange(location: 0, length: 0)
        guard AXValueGetValue(raw as! AXValue, .cfRange, &range) else { return nil }
        return range
    }

    private static func checkSecurity(_ element: AXUIElement) throws {
        if (attribute(element, kAXSubroleAttribute) as? String) == "AXSecureTextField" ||
           (attribute(element, "AXProtectedContent") as? Bool) == true {
            throw DictationError("Dictation is disabled in password fields.")
        }
    }

    private static func inWebContent(_ element: AXUIElement) -> Bool {
        var node = element
        for _ in 0..<20 {
            let role = attribute(node, kAXRoleAttribute) as? String
            if role == "AXWebArea" { return true }
            if role == "AXWindow" || role == "AXApplication" { return false }
            guard let parent = elementAttribute(node, kAXParentAttribute), !CFEqual(node, parent) else { break }
            node = parent
        }
        // If the hierarchy is incomplete, avoid assuming a direct write is reliable.
        return true
    }

    private static func children(_ element: AXUIElement, limit: Int) -> [AXUIElement]? {
        var values: CFArray?
        guard AXUIElementCopyAttributeValues(element, kAXChildrenAttribute as CFString,
                                             0, limit, &values) == .success else { return nil }
        return values as? [AXUIElement]
    }

    // A window alone isn't evidence of a text editor. Require a canvas with no
    // exposed controls besides window chrome, and a standard Paste command.
    private static func onlyWindowControls(_ window: AXUIElement) -> Bool {
        guard let items = children(window, limit: 5), items.count <= 4 else { return false }
        return items.allSatisfy { item in
            let subrole = attribute(item, kAXSubroleAttribute) as? String ?? ""
            return ["AXCloseButton", "AXMinimizeButton", "AXZoomButton", "AXFullScreenButton"].contains(subrole)
        }
    }

    private static func hasPasteCommand(_ pid: pid_t) -> Bool {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.15)
        guard let bar = elementAttribute(app, kAXMenuBarAttribute) else { return false }
        // Bound remote lookups on the main thread. Menu titles vary with language.
        let deadline = ProcessInfo.processInfo.systemUptime + 0.4
        for top in children(bar, limit: 12) ?? [] {
            guard ProcessInfo.processInfo.systemUptime < deadline else { return false }
            guard let menu = children(top, limit: 1)?.first else { continue }
            for item in children(menu, limit: 60) ?? [] {
                guard ProcessInfo.processInfo.systemUptime < deadline else { return false }
                if (attribute(item, "AXMenuItemCmdChar") as? String)?.uppercased() == "V",
                   (attribute(item, "AXMenuItemCmdModifiers") as? Int) == 0,
                   (attribute(item, kAXEnabledAttribute) as? Bool) == true { return true }
            }
        }
        return false
    }

    static func focused() throws -> TextTarget? {
        guard !IsSecureEventInputEnabled() else { throw DictationError("Secure keyboard input is active.") }
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        let pid = app.processIdentifier
        let root = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(root, 0.15)
        // Some accessibility trees activate on the first application role query.
        _ = attribute(root, kAXRoleAttribute)
        guard let field = elementAttribute(root, kAXFocusedUIElementAttribute) else { return nil }
        AXUIElementSetMessagingTimeout(field, 0.15)
        try checkSecurity(field)

        // A contenteditable can report a focused child inside the actual editor.
        // Recheck both identities before sending any text.
        let ancestor = elementAttribute(field, "AXEditableAncestor")
        let editor = ancestor ?? field
        if !CFEqual(editor, field) {
            AXUIElementSetMessagingTimeout(editor, 0.15)
            try checkSecurity(editor)
        }
        let role = attribute(editor, kAXRoleAttribute) as? String ?? ""
        guard (attribute(editor, kAXEnabledAttribute) as? Bool) != false else { return nil }
        let window = elementAttribute(root, kAXFocusedWindowAttribute)
        let selection = range(editor)
        if role == "AXWindow" {
            guard let window, CFEqual(window, field), CFEqual(window, editor),
                  let policy = InsertionPolicy.canvas(
                    subrole: attribute(window, kAXSubroleAttribute) as? String,
                    focused: attribute(window, kAXFocusedAttribute) as? Bool,
                    modal: attribute(window, kAXModalAttribute) as? Bool,
                    hasSheet: (attribute(window, "AXSheets") as? [Any])?.isEmpty == false,
                    onlyWindowControls: onlyWindowControls(window)),
                  let title = attribute(window, kAXTitleAttribute) as? String else { return nil }
            return TextTarget(pid: pid, field: field, window: window, selection: selection,
                              editor: editor, policy: policy, canvas: CanvasSnapshot(title: title))
        }
        let editable = ancestor != nil || (attribute(editor, "AXEditable") as? Bool) == true
        var writable = DarwinBoolean(false)
        AXUIElementIsAttributeSettable(editor, kAXSelectedTextAttribute as CFString, &writable)
        guard let policy = InsertionPolicy.field(role: role, editable: editable, writable: writable.boolValue,
                                                 hasRange: selection != nil,
                                                 inWebContent: writable.boolValue && inWebContent(editor))
        else { return nil }
        return TextTarget(pid: pid, field: field, window: window, selection: selection,
                          editor: editor, policy: policy, canvas: nil)
    }

    private func stillFocused() -> Bool {
        guard let current = try? Self.focused(), current.pid == pid, current.policy == policy,
              current.canvas == canvas,
              CFEqual(field, current.field), CFEqual(editor, current.editor) else { return false }
        if let window {
            guard let newWindow = current.window, CFEqual(window, newWindow) else { return false }
        }
        if let selection {
            guard let now = current.selection,
                  selection.location == now.location && selection.length == now.length else { return false }
        }
        return true
    }

    func insert(_ text: String, allowPaste: Bool) -> InsertionPolicy.Delivery {
        guard !text.isEmpty, text.rangeOfCharacter(from: .newlines) == nil,
              AXIsProcessTrusted(), stillFocused() else { return .recover }
        return policy.deliver(allowPaste: allowPaste, write: {
            var writable = DarwinBoolean(false)
            let key = kAXSelectedTextAttribute as CFString
            guard AXUIElementIsAttributeSettable(editor, key, &writable) == .success,
                  writable.boolValue else { return .unsupported }
            switch AXUIElementSetAttributeValue(editor, key, text as CFString) {
            case .success: return .accepted
            case .cannotComplete: return .uncertain
            default: return .unsupported
            }
        }, paste: {
            if policy == .guardedPaste && !Self.hasPasteCommand(pid) { return false }
            return PasteBridge.paste(text, into: pid, restoreAfter: 1, recheck: stillFocused)
        })
    }
}

// Restore every original type, unless another app has since changed the pasteboard.
// Decline a fallback if we cannot safely round-trip the prior contents.
enum PasteBridge {
    private static var pending: (() -> Void)?
    private static var pendingStamp: Int?
    static func restore() {
        let action = pending
        pending = nil
        pendingStamp = nil
        action?()
    }

    static func copy(_ text: String) {
        restore()
        let board = NSPasteboard.general
        board.prepareForNewContents(with: .currentHostOnly)
        board.setString(text, forType: .string)
    }

    static func paste(_ text: String, into pid: pid_t, restoreAfter delay: TimeInterval,
                      recheck: () -> Bool,
                      post: (CGEvent, pid_t) -> Void = { $0.postToPid($1) }) -> Bool {
        restore()
        let board = NSPasteboard.general
        let old = board.changeCount
        var saved = [NSPasteboardItem]()
        var bytes = 0
        for item in board.pasteboardItems ?? [] {
            let clone = NSPasteboardItem()
            for type in item.types {
                guard !["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType"].contains(type.rawValue),
                      let data = item.data(forType: type) else { return false }
                bytes += data.count
                guard bytes <= 16 * 1024 * 1024, clone.setData(data, forType: type) else { return false }
            }
            saved.append(clone)
        }
        guard let down = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false),
              recheck(), board.changeCount == old else { return false }
        let temporary = NSPasteboardItem()
        guard temporary.setString(text, forType: .string) else { return false }
        temporary.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.TransientType"))
        board.prepareForNewContents(with: .currentHostOnly)
        let wrote = board.writeObjects([temporary])
        let stamp = board.changeCount
        pendingStamp = stamp
        pending = {
            guard board.changeCount == stamp else { return }
            board.prepareForNewContents(with: .currentHostOnly)
            if !saved.isEmpty { board.writeObjects(saved) }
        }
        guard wrote, board.changeCount == stamp else { restore(); return false }
        down.flags = .maskCommand
        up.flags = .maskCommand
        post(down, pid)
        post(up, pid)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            if pendingStamp == stamp { restore() }
        }
        return true
    }
}
