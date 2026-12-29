import Foundation

func testShortcuts() {
    let suite = "Porgu.Tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    typealias Event = ShortcutEvent
    let bindings: [(HoldModifier, Int, UInt64)] = [
        (.leftOption, 58, 0x20), (.rightOption, 61, 0x40),
        (.leftControl, 59, 0x01), (.rightControl, 62, 0x2000),
        (.leftShift, 56, 0x02), (.rightShift, 60, 0x04),
        (.leftCommand, 55, 0x08), (.rightCommand, 54, 0x10)
    ]
    precondition(HoldModifier.allCases.count == bindings.count)
    precondition(HoldShortcut.load(from: defaults) == HoldShortcut(.rightOption))
    for value in ["F5", "F6", "Unknown"] {
        defaults.set(value, forKey: "hotkey")
        precondition(HoldShortcut.load(from: defaults) == HoldShortcut(.rightOption))
    }
    for (modifier, code, mask) in bindings {
        let shortcut = HoldShortcut(modifier)
        shortcut.save(to: defaults)
        precondition(defaults.string(forKey: "hotkey") == modifier.rawValue)
        precondition(HoldShortcut.load(from: defaults) == shortcut)
        let press = Event(.flags, code, flags: mask)
        var recorder = ShortcutRecorder()
        recorder.receive(press)
        precondition(!recorder.canSave)
        recorder.receive(Event(.flags, code))
        precondition(recorder.canSave && recorder.preview == shortcut)
        var state = ShortcutState()
        for (_, otherCode, otherMask) in bindings where otherCode != code {
            precondition(state.handle(Event(.flags, otherCode, flags: otherMask), shortcut: shortcut) == (.none, false))
        }
        precondition(state.handle(press, shortcut: shortcut) == (.begin, false))
        precondition(state.handle(press, shortcut: shortcut) == (.none, false))
        precondition(state.handle(Event(.flags, code), shortcut: shortcut) == (.end, false))
        precondition(state.handle(press, shortcut: shortcut) == (.begin, false))
        precondition(state.handle(Event(.down, 0, flags: mask), shortcut: shortcut) == (.interrupt, false))
        precondition(state.handle(Event(.flags, code), shortcut: shortcut) == (.none, false))
    }

    let ctrl = Event(.flags, 59, flags: 0x40001)
    let ctrlShift = Event(.flags, 60, flags: 0x60005)
    let ctrlUp = Event(.flags, 59)
    let shiftUp = Event(.flags, 60, flags: 0x40001)
    let space = Event(.down, 49, flags: 0x60005)
    var recorder = ShortcutRecorder()
    recorder.receive(ctrl)
    recorder.receive(ctrlShift)
    recorder.receive(shiftUp)
    recorder.receive(ctrlUp)
    let pair = HoldShortcut(modifiers: 5, keyCode: nil)!
    precondition(recorder.canSave && recorder.preview == pair)
    pair.save(to: defaults)
    precondition(HoldShortcut.load(from: defaults) == pair)
    var state = ShortcutState()
    precondition(state.handle(ctrl, shortcut: pair) == (.none, false))
    precondition(state.handle(ctrlShift, shortcut: pair) == (.begin, false))
    precondition(state.handle(shiftUp, shortcut: pair) == (.end, false))
    precondition(state.handle(ctrlUp, shortcut: pair) == (.none, false))

    for modifiersFirst in [true, false] {
        let combo = HoldShortcut(modifiers: 5, keyCode: 49)!
        let release = modifiersFirst ? [shiftUp, ctrlUp, Event(.up, 49)] :
            [Event(.up, 49, flags: 5), shiftUp, ctrlUp]
        for event in [ctrl, ctrlShift, space] + release { recorder.receive(event) }
        precondition(recorder.canSave && recorder.preview == combo)
        combo.save(to: defaults)
        precondition(HoldShortcut.load(from: defaults) == combo)
        for event in [ctrl, ctrlShift, Event(.down, 49), Event(.down, 49, flags: 7)] {
            precondition(state.handle(event, shortcut: combo) == (.none, false))
        }
        precondition(state.handle(space, shortcut: combo) == (.begin, true))
        for (index, event) in release.enumerated() {
            precondition(state.handle(event, shortcut: combo) == (index == 0 ? .end : .none, event.code == 49))
        }
    }

    // Function keys are available only when explicitly recorded.
    for code in [96, 97, 100, 0] {
        let press = Event(.down, code)
        let repeated = Event(.down, code, repeatKey: true)
        let up = Event(.up, code)
        for event in [press, repeated, up] { recorder.receive(event) }
        let single = HoldShortcut(modifiers: 0, keyCode: code)!
        precondition(recorder.canSave && recorder.preview == single && single.preset == nil)
        single.save(to: defaults)
        precondition(HoldShortcut.load(from: defaults) == single)
        precondition(state.handle(press, shortcut: HoldShortcut(.rightOption)) == (.none, false))
        precondition(state.handle(up, shortcut: single) == (.none, false))
        precondition(state.handle(repeated, shortcut: single) == (.none, false))
        precondition(state.handle(Event(.down, code, flags: 1), shortcut: single) == (.none, false))
        precondition(state.handle(press, shortcut: single) == (.begin, true))
        precondition(state.handle(repeated, shortcut: single) == (.none, true))
        precondition(state.handle(Event(.down, 53), shortcut: single) == (.cancel, true))
        precondition(state.handle(Event(.up, 53), shortcut: single) == (.none, true))
        precondition(state.handle(up, shortcut: single) == (.none, true))
        precondition(state.handle(press, shortcut: single) == (.begin, true))
        precondition(state.handle(up, shortcut: single) == (.end, true))
    }
    for event in [Event(.down, 0), Event(.down, 1), Event(.up, 0), Event(.up, 1)] { recorder.receive(event) }
    precondition(!recorder.canSave && recorder.error != nil)
    recorder.receive(ctrl)
    recorder.receive(ctrlUp)
    precondition(recorder.canSave && recorder.preview == HoldShortcut(.leftControl))
    let plainV = HoldShortcut(modifiers: 0, keyCode: 9)!
    precondition(state.handle(Event(.down, 9, flags: 0x100000), shortcut: plainV) == (.none, false))
    for code in [-1, 53, 56, 57, 63, 128] {
        precondition(HoldShortcut(modifiers: 0, keyCode: code) == nil)
    }
    precondition(HoldShortcut(modifiers: 0, keyCode: nil) == nil)
    precondition(HoldShortcut(modifiers: 0x40000, keyCode: nil) == nil)
    print("Eight presets, shortcut recording, saved choices, cancellation, repeat and release order passed.")
}
