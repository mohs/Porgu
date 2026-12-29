func testInsertion() {
    typealias Policy = InsertionPolicy
    for role in ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"] {
        precondition(Policy.field(role: role, editable: true, writable: true, hasRange: true, inWebContent: false) == .direct)
        precondition(Policy.field(role: role, editable: true, writable: true, hasRange: true, inWebContent: true) == .paste)
        precondition(Policy.field(role: role, editable: false, writable: false, hasRange: false, inWebContent: false) == .paste)
    }
    for role in ["AXStaticText", "AXWebArea", "AXGroup", "AXButton", "AXLink", "AXWindow", "AXMenuItem"] {
        precondition(Policy.field(role: role, editable: false, writable: false, hasRange: true, inWebContent: false) == nil)
    }
    precondition(Policy.field(role: "AXGroup", editable: true, writable: false, hasRange: false, inWebContent: false) == .paste)
    precondition(Policy.field(role: "AXWebArea", editable: true, writable: true, hasRange: true, inWebContent: true) == .paste)
    precondition(Policy.field(role: "AXSecureTextField", editable: true, writable: true, hasRange: true, inWebContent: false) == nil)
    func canvas(_ subrole: String? = "AXStandardWindow", focused: Bool? = true, modal: Bool? = false,
                sheet: Bool = false, chromeOnly: Bool = true) -> Policy? {
        Policy.canvas(subrole: subrole, focused: focused, modal: modal, hasSheet: sheet, onlyWindowControls: chromeOnly)
    }
    precondition(canvas() == .guardedPaste)
    precondition(canvas("AXDialog") == nil && canvas(nil) == nil)
    precondition(canvas(focused: false) == nil && canvas(focused: nil) == nil)
    precondition(canvas(modal: true) == nil && canvas(modal: nil) == nil)
    precondition(canvas(sheet: true) == nil && canvas(chromeOnly: false) == nil)

    func check(_ policy: Policy, _ enabled: Bool, _ direct: Policy.Write, _ pasted: Bool,
               _ expected: [String], _ result: Policy.Delivery) {
        var calls = [String]()
        let delivered = policy.deliver(allowPaste: enabled, write: {
            calls.append("write")
            return direct
        }, paste: {
            calls.append("paste")
            return pasted
        })
        precondition(calls == expected && delivered == result, "Unexpected delivery: \(policy) \(calls)")
    }
    check(.paste, true, .accepted, true, ["paste"], .pasted)
    check(.paste, true, .accepted, false, ["paste"], .recover)
    check(.paste, false, .accepted, true, ["write"], .written)
    check(.paste, false, .unsupported, true, ["write"], .recover)
    check(.guardedPaste, true, .accepted, true, ["paste"], .pasted)
    check(.guardedPaste, false, .accepted, true, [], .recover)
    check(.guardedPaste, true, .accepted, false, ["paste"], .recover)
    check(.direct, true, .accepted, true, ["write"], .written)
    check(.direct, true, .unsupported, true, ["write", "paste"], .pasted)
    check(.direct, true, .uncertain, true, ["write"], .recover)
    check(.direct, false, .unsupported, true, ["write"], .recover)
    print("Control capabilities, insertion and fallback checks passed.")
}
