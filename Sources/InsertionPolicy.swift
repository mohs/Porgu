// Classify the focused control, never the app that owns it.
enum InsertionPolicy {
    case direct, paste, guardedPaste

    static func field(role: String, editable: Bool, writable: Bool,
                      hasRange: Bool, inWebContent: Bool) -> Self? {
        let textRole = ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"].contains(role)
        if ["AXButton", "AXMenuItem", "AXLink", "AXWindow", "AXSecureTextField"].contains(role) { return nil }
        // Selected text on a page or in a label is not necessarily editable.
        if !editable && (role == "AXWebArea" || role == "AXStaticText") { return nil }
        guard textRole || editable || writable else { return nil }
        // Web editors can acknowledge a write without delivering an input event.
        if writable && hasRange && !inWebContent { return .direct }
        return .paste
    }

    static func canvas(subrole: String?, focused: Bool?, modal: Bool?, hasSheet: Bool,
                       onlyWindowControls: Bool) -> Self? {
        guard subrole == "AXStandardWindow", focused == true, modal == false,
              !hasSheet, onlyWindowControls else { return nil }
        return .guardedPaste
    }

    enum Write { case accepted, unsupported, uncertain }
    enum Delivery { case written, pasted, recover }

    func deliver(allowPaste: Bool, write: () -> Write, paste: () -> Bool) -> Delivery {
        if self == .direct || (self == .paste && !allowPaste) {
            switch write() {
            case .accepted: return .written
            case .uncertain: return .recover // A timed-out write could still take effect.
            case .unsupported: break
            }
        }
        return allowPaste && paste() ? .pasted : .recover
    }
}
