import Foundation

enum HoldModifier: String, CaseIterable, Identifiable {
    case rightOption = "Right Option", leftOption = "Left Option"
    case rightControl = "Right Control", leftControl = "Left Control"
    case rightShift = "Right Shift", leftShift = "Left Shift"
    case rightCommand = "Right Command", leftCommand = "Left Command"

    var id: String { rawValue }

    // macOS virtual key codes and device-specific flags from IOKit/hidsystem/IOLLEvent.h.
    var binding: (code: Int, mask: UInt64, glyph: String) {
        switch self {
        case .rightOption:  return (61, 0x40, "⌥")
        case .leftOption:   return (58, 0x20, "⌥")
        case .rightControl: return (62, 0x2000, "⌃")
        case .leftControl:  return (59, 0x01, "⌃")
        case .rightShift:   return (60, 0x04, "⇧")
        case .leftShift:    return (56, 0x02, "⇧")
        case .rightCommand: return (54, 0x10, "⌘")
        case .leftCommand:  return (55, 0x08, "⌘")
        }
    }

    static let allMasks = allCases.reduce(UInt64(0)) { $0 | $1.binding.mask }
    static let byCode = Dictionary(uniqueKeysWithValues: allCases.map { ($0.binding.code, $0) })
}

struct HoldShortcut: Hashable {
    let modifiers: UInt64
    let keyCode: Int?

    init(_ modifier: HoldModifier) {
        modifiers = modifier.binding.mask
        keyCode = nil
    }

    init?(modifiers: UInt64, keyCode: Int?) {
        guard modifiers & ~HoldModifier.allMasks == 0 else { return nil }
        if let code = keyCode {
            guard (0...127).contains(code), HoldModifier.byCode[code] == nil,
                  ![53, 57, 63].contains(code) else { return nil } // Escape, Caps Lock, Fn
        } else if modifiers == 0 { return nil }
        self.modifiers = modifiers
        self.keyCode = keyCode
    }

    var preset: HoldModifier? {
        guard keyCode == nil else { return nil }
        return HoldModifier.allCases.first { $0.binding.mask == modifiers }
    }

    static func load(from defaults: UserDefaults = .standard) -> Self {
        if let name = defaults.string(forKey: "hotkey"), let modifier = HoldModifier(rawValue: name) {
            return Self(modifier)
        }
        if let saved = defaults.dictionary(forKey: "hotkey") as? [String: Int],
           let mask = saved["modifiers"], mask >= 0,
           let shortcut = Self(modifiers: UInt64(mask), keyCode: saved["keyCode"]) {
            return shortcut
        }
        return Self(.rightOption)
    }

    func save(to defaults: UserDefaults = .standard) {
        if let preset {
            defaults.set(preset.rawValue, forKey: "hotkey")
        } else {
            var saved = ["modifiers": Int(modifiers)]
            saved["keyCode"] = keyCode
            defaults.set(saved, forKey: "hotkey")
        }
    }
}

struct ShortcutEvent {
    enum Kind { case flags, down, up }
    let kind: Kind
    let code: Int
    let modifiers: UInt64
    let isRepeat: Bool
    let hasUnidentifiedModifier: Bool

    init(_ kind: Kind, _ code: Int, flags: UInt64 = 0, repeatKey: Bool = false) {
        self.kind = kind
        self.code = code
        self.modifiers = flags & HoldModifier.allMasks
        self.isRepeat = repeatKey
        // Synthetic shortcuts such as a posted ⌘V can lack device-side flags.
        // Never treat those as a press of an unmodified typing key.
        self.hasUnidentifiedModifier = (flags & 0x1e0000) != 0 && modifiers == 0
    }

    var pressedModifier: Bool {
        guard kind == .flags, let modifier = HoldModifier.byCode[code] else { return false }
        return modifiers & modifier.binding.mask != 0
    }
}

// A preview is editable until the user explicitly accepts it. Keep the full
// combination during release, even when a modifier comes up before the key.
struct ShortcutRecorder {
    private(set) var preview: HoldShortcut?
    private(set) var error: String?
    private var modifiers: UInt64 = 0
    private var down: Int?
    var holding: Bool { modifiers != 0 || down != nil }
    var canSave: Bool { !holding && preview != nil && error == nil }

    mutating func receive(_ event: ShortcutEvent) {
        guard !event.isRepeat else { return }
        let wasHolding = holding
        modifiers = event.modifiers
        switch event.kind {
        case .flags:
            guard event.pressedModifier else { return }
        case .down:
            if down == nil {
                down = event.code
            } else {
                error = "Use only one regular key with your modifiers."
                return
            }
        case .up:
            if down == event.code { down = nil }
            return
        }
        if !wasHolding { error = nil }
        guard error == nil else { return }
        if event.kind == .flags && down != nil {
            error = "Hold the modifiers first, then press the key."
            return
        }
        preview = HoldShortcut(modifiers: modifiers, keyCode: down)
        if preview == nil { error = "Try another key or combination." }
    }
}

struct ShortcutState {
    enum Action { case begin, end, interrupt, cancel, none }
    private(set) var held = false
    // Swallow the matching repeats and key-up even after early release or Esc.
    private var swallowedKey: Int?
    private var escapeDown = false

    mutating func handle(_ event: ShortcutEvent, shortcut: HoldShortcut,
                         canCancel: Bool = false) -> (action: Action, consume: Bool) {
        if event.code == 53 {
            if escapeDown {
                if event.kind == .up { escapeDown = false }
                return (.none, true)
            }
            if event.kind == .down && (held || canCancel) {
                held = false
                escapeDown = true
                return (.cancel, true)
            }
            return (.none, false)
        }
        if event.code == swallowedKey {
            guard event.kind == .up else { return (.none, true) }
            swallowedKey = nil
            defer { held = false }
            return (held ? .end : .none, true)
        }
        if held {
            if event.kind == .flags && (event.modifiers & shortcut.modifiers) != shortcut.modifiers {
                held = false
                return (.end, false)
            }
            if event.kind == .down || (event.pressedModifier && event.modifiers != shortcut.modifiers) {
                held = false
                return (.interrupt, false)
            }
            return (.none, false)
        }
        guard swallowedKey == nil, shortcut.modifiers == event.modifiers,
              !event.isRepeat, !event.hasUnidentifiedModifier else {
            return (.none, false)
        }
        if let key = shortcut.keyCode {
            guard event.kind == .down, event.code == key else { return (.none, false) }
            swallowedKey = key
        } else {
            guard event.pressedModifier else { return (.none, false) }
        }
        held = true
        return (.begin, swallowedKey != nil)
    }
}
