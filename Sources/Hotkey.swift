import AppKit
import ApplicationServices

// Match physical codes and side-specific flags without translating typed text.
final class Hotkey {
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var state = ShortcutState()
    private var pending: DispatchWorkItem?
    var key = HoldShortcut(.rightOption) {
        didSet { if oldValue != key { reset() } }
    }
    var paused = false {
        didSet { if paused { reset() } }
    }
    var perform: (ShortcutState.Action) -> Void = { _ in }
    var canCancel = false

    func install() -> Bool {
        if let tap, CFMachPortIsValid(tap) {
            if !CGEvent.tapIsEnabled(tap: tap) { CGEvent.tapEnable(tap: tap, enable: true) }
            return CGEvent.tapIsEnabled(tap: tap)
        }
        uninstall()
        let events: [CGEventType] = [.flagsChanged, .keyDown, .keyUp]
        let mask = events.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
            options: .defaultTap, eventsOfInterest: mask, callback: { _, type, event, context in
                guard let context else { return Unmanaged.passUnretained(event) }
                let hotkey = Unmanaged<Hotkey>.fromOpaque(context).takeUnretainedValue()
                return hotkey.handle(type, event) ? nil : Unmanaged.passUnretained(event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return false }
        tap = port
        let runSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        source = runSource
        CFRunLoopAddSource(CFRunLoopGetMain(), runSource, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        return true
    }

    func uninstall() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        source = nil
        tap = nil
        reset()
    }

    private func reset() {
        pending?.cancel()
        pending = nil
        state = ShortcutState()
    }

    private func send(_ action: ShortcutState.Action) {
        guard action != .none else { return }
        if let pending {
            pending.cancel()
            self.pending = nil
            return
        }
        // Give normal typing (especially Shift + a letter) a chance to pass
        // through before opening the microphone on modifier-only shortcuts.
        if action == .begin && key.keyCode == nil {
            let work = DispatchWorkItem { [weak self] in
                self?.pending = nil
                self?.perform(.begin)
            }
            pending = work
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(140), execute: work)
        } else {
            DispatchQueue.main.async { [weak self] in
                guard let self, !self.paused else { return }
                self.perform(action)
            }
        }
    }

    func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            reset()
            send(.cancel)
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        guard !paused else { return false }
        let kind: ShortcutEvent.Kind = type == .flagsChanged ? .flags : type == .keyDown ? .down : .up
        let input = ShortcutEvent(kind, Int(event.getIntegerValueField(.keyboardEventKeycode)),
                                  flags: event.flags.rawValue,
                                  repeatKey: type == .keyDown && event.getIntegerValueField(.keyboardEventAutorepeat) != 0)
        let result = state.handle(input, shortcut: key, canCancel: canCancel)
        send(result.action)
        return result.consume
    }

    deinit { uninstall() }
}
