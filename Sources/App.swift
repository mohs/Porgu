import AppKit
import AVFoundation
import ServiceManagement
import SwiftUI

@main
@MainActor
struct Porgu {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppModel()
    private var status: NSStatusItem!
    private let popover = NSPopover()
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.target = self
        status.button?.action = #selector(toggleMenu)
        status.button?.toolTip = "Porgu"
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: MenuView(model: model))
        model.showSettings = { [weak self] in self?.settings() }
        model.closeMenu = { [weak self] in self?.popover.performClose(nil) }
        model.updateIcon = { [weak self] active in
            self?.status.button?.image = NSImage(systemSymbolName: active ? "mic.fill" : "waveform",
                accessibilityDescription: active ? "Porgu recording" : "Porgu")
            self?.status.button?.contentTintColor = active ? .systemRed : nil
        }
        model.start()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(sleeping(_:)),
            name: NSWorkspace.willSleepNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(sleeping(_:)),
            name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(sleeping(_:)),
            name: NSWorkspace.screensDidSleepNotification, object: nil)
        if !model.hasPermissions || !UserDefaults.standard.bool(forKey: "seenSetup") { settings() }
    }

    @objc private func sleeping(_ note: Notification) { model.cancel(silent: true) }

    func applicationWillTerminate(_ notification: Notification) {
        model.cancel(silent: true)
        PasteBridge.restore()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        settings()
        return true
    }

    @objc private func toggleMenu() {
        if popover.isShown { popover.performClose(nil); return }
        guard let button = status.button else { return }
        model.refresh()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    private func settings() {
        popover.performClose(nil)
        model.refresh()
        if window == nil {
            let controller = NSHostingController(rootView: SettingsView(model: model))
            let panel = NSWindow(contentViewController: controller)
            panel.title = "Porgu"
            panel.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
            panel.titlebarAppearsTransparent = true
            panel.titleVisibility = .hidden
            panel.isReleasedWhenClosed = false
            panel.center()
            window = panel
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        UserDefaults.standard.set(true, forKey: "seenSetup")
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published var language = Language(rawValue: UserDefaults.standard.string(forKey: "language") ?? "") ?? .automatic {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: "language") }
    }
    @Published var holdKey = HoldShortcut.load() {
        didSet {
            hotkey.key = holdKey
            holdKey.save()
        }
    }
    @Published var capture: ShortcutCapture? {
        didSet {
            oldValue?.stop()
            hotkey.paused = capture != nil
        }
    }
    @Published var input = UserDefaults.standard.string(forKey: "input") ?? "" {
        didSet { UserDefaults.standard.set(input, forKey: "input") }
    }
    @Published var tidy = UserDefaults.standard.object(forKey: "tidy") as? Bool ?? true {
        didSet { UserDefaults.standard.set(tidy, forKey: "tidy") }
    }
    @Published var allowPaste = UserDefaults.standard.object(forKey: "allowPaste") as? Bool ?? true {
        didSet { UserDefaults.standard.set(allowPaste, forKey: "allowPaste") }
    }

    @Published var microphones: [Microphone] = []
    @Published var hasMic = false
    @Published var hasAccessibility = false
    @Published var hasShortcut = false
    @Published var launchAtLogin = false
    // The setup field is temporary and is cleared when Settings closes.
    @Published var trialText = ""
    @Published var problem: String?
    @Published private(set) var loaded = false
    @Published private(set) var loadingError: String?
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var pendingText: String?
    @Published private(set) var meter = Array(repeating: Float(0), count: 23)
    @Published private(set) var started = Date()
    @Published private(set) var message = ""

    enum Phase { case idle, listening, processing, notice, recovery }
    var hasPermissions: Bool { hasMic && hasAccessibility && hasShortcut }
    var ready: Bool { hasPermissions && loaded }
    var busy: Bool { phase == .listening || phase == .processing }
    var status: String {
        if loadingError != nil { return "Model error" }
        if !loaded { return "Loading models…" }
        if !hasPermissions { return "Setup needed" }
        switch phase {
        case .listening: return "Listening"
        case .processing: return "Transcribing…"
        case .recovery: return "Text ready to copy"
        default: return "Ready"
        }
    }
    var showSettings: () -> Void = {}
    var closeMenu: () -> Void = {}
    var updateIcon: (Bool) -> Void = { _ in }
    private let hotkey = Hotkey()
    private let audio = DictationAudio()
    private lazy var overlay = FloatingPanel(model: self)
    private var target: TextTarget?
    private var current = UUID()
    private var timeout: DispatchWorkItem?
    private var preferencesTimer: Timer?

    func start() {
        updateIcon(false)
        hotkey.perform = { [weak self] action in
            guard let self else { return }
            switch action {
            case .begin: self.begin()
            case .end: self.release()
            case .interrupt: if self.phase == .listening { self.cancel(silent: true) }
            case .cancel: if self.busy || self.pendingText != nil { self.cancel() }
            case .none: break
            }
        }
        refresh()
        load()
    }

    func load() {
        loadingError = nil
        guard let folder = Bundle.main.resourceURL?.appendingPathComponent("Models") else {
            loadingError = "Porgu’s model folder is missing."
            return
        }
        audio.prepare(folder: folder) { [weak self] error in
            self?.loaded = error == nil
            self?.loadingError = error?.localizedDescription
            if error != nil { self?.showSettings() }
        }
    }

    func refresh() {
        refreshPermissions()
        microphones = Microphone.inputs()
        launchAtLogin = SMAppService.mainApp.status == .enabled
        hotkey.key = holdKey
    }

    func refreshPermissions() {
        let mic = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        let ax = AXIsProcessTrusted()
        if hasMic != mic { hasMic = mic }
        if hasAccessibility != ax { hasAccessibility = ax }
        let tap = ax && hotkey.install()
        if hasShortcut != tap { hasShortcut = tap }
        if !ax { hotkey.uninstall() }
        if busy && !hasPermissions { cancel(silent: true) }
    }

    func watchPermissions(_ on: Bool) {
        preferencesTimer?.invalidate()
        preferencesTimer = nil
        if on {
            preferencesTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
                DispatchQueue.main.async { self?.refreshPermissions() }
            }
        }
    }

    func recordShortcut() {
        guard !busy, capture == nil else { return }
        let session = ShortcutCapture()
        capture = session
        session.start { [weak self] in self?.capture = nil }
    }

    func requestMic() {
        if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] _ in
                DispatchQueue.main.async { self?.refresh() }
            }
        } else { openPrivacy("Microphone") }
    }
    func requestAccess() {
        if !hasAccessibility {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
            _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
        }
        openPrivacy(hasAccessibility ? "ListenEvent" : "Accessibility")
    }
    private func openPrivacy(_ pane: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_\(pane)") {
            NSWorkspace.shared.open(url)
        }
    }
    func changeLogin(_ enable: Bool) {
        do {
            if enable { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            refresh()
        } catch { problem = error.localizedDescription }
    }

    private func begin() {
        guard !busy, capture == nil else { return }
        if phase == .recovery { overlay.show(); return }
        if !ready { showSettings(); return }
        closeMenu()
        timeout?.cancel()
        pendingText = nil
        current = UUID()
        let id = current
        do {
            target = try TextTarget.focused()
            meter = Array(repeating: 0, count: meter.count)
            try audio.start(language: language, input: input, level: { [weak self] amplitude in
                guard let self, self.current == id, self.phase == .listening else { return }
                self.meter = Array(self.meter.dropFirst()) + [amplitude]
            }, failed: { [weak self] error in
                guard let self, self.current == id else { return }
                self.cancel(silent: true)
                self.notice(error.localizedDescription, seconds: 4)
            })
            started = Date()
            phase = .listening
            hotkey.canCancel = true
            updateIcon(true)
            overlay.show()
            // Also caps capture if macOS loses the key-up event.
            schedule(after: 300) { [weak self] in
                self?.cancel(silent: true)
                self?.notice("Recording cancelled at the five-minute safety limit.", seconds: 4)
            }
        } catch { target = nil; notice(error.localizedDescription, seconds: 4) }
    }

    private func release() {
        guard phase == .listening else { return }
        timeout?.cancel()
        let id = current
        phase = .processing
        updateIcon(false)
        audio.finish(tidy: tidy) { [weak self] result in
            guard let self, self.current == id, self.phase == .processing else { return }
            self.hotkey.canCancel = false
            defer { self.target = nil }
            switch result {
            case .failure(let error): self.notice(error.localizedDescription, seconds: 4)
            case .success(nil):
                if Date().timeIntervalSince(self.started) < 0.35 { self.hide() }
                else { self.notice("No speech detected") }
            case .success(.some(let result)):
                let delivery = self.target?.insert(result.text, allowPaste: self.allowPaste) ?? .recover
                if delivery != .recover {
                    self.hide()
                    // Custom editors can silently intercept a paste. Offer a short-lived
                    // copy in the menu without blocking the next dictation.
                    if delivery == .pasted || self.target?.policy == .paste {
                        self.pendingText = result.text
                        self.schedule(after: 60) { [weak self] in self?.pendingText = nil }
                    }
                } else {
                    self.pendingText = result.text
                    self.phase = .recovery
                    self.hotkey.canCancel = true
                    self.overlay.show()
                    self.schedule(after: 60) { [weak self] in self?.hide() }
                }
            }
        }
    }

    func copyResult() {
        if let text = pendingText { PasteBridge.copy(text) }
        pendingText = nil
        hotkey.canCancel = false
        notice("Copied on this Mac")
    }

    func cancel(silent: Bool = false) {
        current = UUID()
        if busy { audio.cancel() }
        target = nil
        updateIcon(false)
        hide()
        if !silent { notice("Cancelled", seconds: 0.85) }
    }

    private func schedule(after seconds: Double, action: @escaping () -> Void) {
        timeout?.cancel()
        let work = DispatchWorkItem(block: action)
        timeout = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }
    private func notice(_ text: String, seconds: Double = 1.5) {
        message = text
        phase = .notice
        overlay.show()
        schedule(after: seconds) { [weak self] in self?.hide() }
    }
    private func hide() {
        timeout?.cancel()
        pendingText = nil
        hotkey.canCancel = false
        phase = .idle
        overlay.orderOut(nil)
    }
}
