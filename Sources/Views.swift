import AppKit
import SwiftUI

private let iris = Color(red: 0.43, green: 0.34, blue: 0.94)

@MainActor
private struct Brand: View {
    @ObservedObject var model: AppModel
    var body: some View {
        HStack(spacing: 9) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable().interpolation(.high).frame(width: 42, height: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text("Porgu").font(.system(size: 18, weight: .bold, design: .rounded))
                HStack(spacing: 5) {
                    Circle().fill(model.ready ? Color.green : Color.orange).frame(width: 6, height: 6)
                    Text(model.status).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
    }
}

@MainActor
private struct LanguageControl: View {
    @ObservedObject var model: AppModel
    var body: some View {
        Picker("Language", selection: $model.language) {
            ForEach(Language.allCases) { item in
                Text(item.label).tag(item)
            }
        }.labelsHidden().pickerStyle(.segmented).disabled(model.busy)
    }
}

@MainActor
private struct MicPicker: View {
    @ObservedObject var model: AppModel
    var body: some View {
        Picker("Microphone", selection: $model.input) {
            Text("System default").tag("")
            ForEach(model.microphones) { mic in Text(mic.name).tag(mic.id) }
            if !model.input.isEmpty && !model.microphones.contains(where: { $0.id == model.input }) {
                Text("Disconnected").tag(model.input)
            }
        }
        .labelsHidden().disabled(model.busy)
    }
}

@MainActor
struct MenuView: View {
    @ObservedObject var model: AppModel
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                Brand(model: model)
                Button { model.showSettings() } label: {
                    Image(systemName: "gearshape").font(.title3).padding(5)
                }.buttonStyle(.plain).help("Settings")
            }
            if model.pendingText != nil {
                Button("Copy last dictation") { model.copyResult() }
                    .buttonStyle(.borderedProminent)
            } else if !model.hasPermissions || model.loadingError != nil {
                Button("Finish setup…") { model.showSettings() }.buttonStyle(.borderedProminent)
            } else {
                HStack(spacing: 12) {
                    Group {
                        if let preset = model.holdKey.preset {
                            Text(preset.binding.glyph)
                        } else {
                            Image(systemName: "keyboard")
                        }
                    }
                        .font(.system(size: 20, weight: .medium, design: .rounded))
                        .frame(width: 42, height: 36)
                        .background(.background, in: RoundedRectangle(cornerRadius: 8))
                        .shadow(color: .black.opacity(0.16), radius: 1, y: 2)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Hold \(model.holdKey.title) to speak").fontWeight(.medium)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityLabel("Hold \(model.holdKey.spokenTitle) to speak")
                        Text("Release to type  ·  Esc to cancel").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }.padding(12).background(iris.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
            }
            LanguageControl(model: model)
            HStack {
                Image(systemName: "mic").foregroundStyle(.secondary)
                MicPicker(model: model).frame(maxWidth: .infinity)
            }
            Toggle("Smart formatting", isOn: $model.tidy).toggleStyle(.switch).controlSize(.small)
                .disabled(model.busy)
            Divider()
            HStack {
                Label("On this Mac", systemImage: "lock.fill").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Quit Porgu") { NSApp.terminate(nil) }.buttonStyle(.plain).keyboardShortcut("q")
            }
        }
        .padding(18).frame(width: 318).tint(iris)
    }
}

@MainActor
struct SettingsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Brand(model: model)
                Label("Offline", systemImage: "lock.fill")
                    .font(.callout).foregroundStyle(.secondary)
            }
            if let error = model.loadingError {
                HStack {
                    Text(error).lineLimit(3).foregroundStyle(.red)
                    Spacer()
                    Button("Retry") { model.load() }
                }
            }
            VStack(alignment: .leading, spacing: 11) {
                accessRow("Microphone", "Capture your voice only while you hold the key.",
                          "mic.fill", model.hasMic, model.requestMic)
                Divider()
                accessRow("Accessibility", "Use your shortcut and type into the active field.",
                          "accessibility", model.hasAccessibility, model.requestAccess)
                if model.hasAccessibility && !model.hasShortcut {
                    Divider()
                    accessRow("Input Monitoring", "Enable Porgu, then quit and reopen it.",
                              "keyboard", false, model.requestAccess)
                }
            }.card()

            VStack(alignment: .leading, spacing: 12) {
                LabeledContent("Hold to talk") {
                    HStack(spacing: 8) {
                        Picker("Hold to talk", selection: $model.holdKey) {
                            if model.holdKey.preset == nil {
                                Text(model.holdKey.title).tag(model.holdKey)
                                Divider()
                            }
                            ForEach(HoldModifier.allCases) { modifier in
                                Text(modifier.rawValue).tag(HoldShortcut(modifier))
                            }
                        }.labelsHidden().frame(width: 172).help(model.holdKey.spokenTitle)
                        Button("Record Shortcut…") { model.recordShortcut() }
                    }
                }
                LabeledContent("Microphone") {
                    MicPicker(model: model).frame(width: 220)
                }
                Divider()
                LabeledContent("Language") {
                    LanguageControl(model: model).frame(width: 264)
                }
                Text("Automatic picks English or Farsi once per recording.")
                    .font(.caption).foregroundStyle(.secondary)
                Divider()
                option("Smart formatting", "Tidy spacing, English fillers and Persian punctuation.", $model.tidy)
                option("Allow paste fallback", "Use the clipboard briefly when direct insertion is unreliable.", $model.allowPaste)
                option("Open at login", "Keep Porgu in your menu bar.", Binding(
                    get: { model.launchAtLogin }, set: { model.changeLogin($0) }))
            }.card().disabled(model.busy)

            VStack(alignment: .leading, spacing: 7) {
                Text("Try dictation").font(.headline)
                TextField("Click here, hold \(model.holdKey.title) and speak", text: $model.trialText, axis: .vertical)
                    .textFieldStyle(.roundedBorder).lineLimit(1...2)
                    .disabled(!model.ready)
                Text("Release to type. Press Esc to cancel.").font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button("Done") { NSApp.keyWindow?.close() }
                    .disabled(model.busy)
            }
        }
        .padding(.horizontal, 24).padding(.bottom, 20).padding(.top, 34)
        .frame(width: 496).background(Color(nsColor: .windowBackgroundColor)).tint(iris)
        .sheet(item: $model.capture) { session in
            ShortcutSheet(session: session, model: model)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willResignActiveNotification)) { _ in
            if model.capture != nil { model.capture = nil }
        }
        .onAppear { model.watchPermissions(true) }
        .onDisappear {
            model.capture = nil
            model.trialText = ""
            model.watchPermissions(false)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in model.refresh() }
        .alert("Porgu", isPresented: Binding(get: { model.problem != nil }, set: { if !$0 { model.problem = nil } })) {
            Button("OK") { model.problem = nil }
        } message: { Text(model.problem ?? "") }
    }

    private func accessRow(_ title: String, _ subtitle: String, _ icon: String,
                           _ allowed: Bool, _ grant: @escaping () -> Void) -> some View {
        HStack(spacing: 11) {
            Image(systemName: icon).foregroundStyle(iris).font(.title3).frame(width: 23)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).fontWeight(.medium)
                Text(subtitle).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if allowed {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    .font(.title3).accessibilityLabel("Allowed")
            } else {
                Button("Enable", action: grant).buttonStyle(.borderedProminent)
            }
        }
    }

    private func option(_ label: String, _ explanation: String, _ setting: Binding<Bool>) -> some View {
        Toggle(isOn: setting) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                Text(explanation).font(.caption).foregroundStyle(.secondary)
            }
        }.toggleStyle(.switch).controlSize(.small)
    }
}

@MainActor
private struct ShortcutSheet: View {
    @ObservedObject var session: ShortcutCapture
    @ObservedObject var model: AppModel

    var body: some View {
        let recorder = session.recorder
        VStack(spacing: 16) {
            Image(systemName: "keyboard").font(.system(size: 30)).foregroundStyle(iris)
            Text("Record Shortcut").font(.title2.bold())
            Text("Press and release a key or combination. Hold any modifiers first. Left and right keys are distinct.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary)
            Text(recorder.preview?.spokenTitle ?? "Waiting for a key…")
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44).padding(.horizontal, 10)
                .background(iris.opacity(0.10), in: RoundedRectangle(cornerRadius: 9))
            Group {
                if let error = recorder.error {
                    Text(error).foregroundStyle(.red)
                } else if recorder.preview?.keyCode != nil {
                    Text("Porgu will use this shortcut in every app. You’ll lose its usual action while Porgu is running.")
                } else {
                    Text("Press another shortcut to try again. Esc cancels.")
                }
            }.font(.callout).multilineTextAlignment(.center).frame(minHeight: 36)
            HStack {
                Button("Cancel") { model.capture = nil }
                Spacer()
                Button("Use Shortcut") {
                    if let shortcut = recorder.preview {
                        model.holdKey = shortcut
                        model.capture = nil
                    }
                }.buttonStyle(.borderedProminent).disabled(!recorder.canSave)
            }
        }
        .padding(24).frame(width: 388).tint(iris)
    }
}

private extension View {
    func card() -> some View {
        self.padding(15).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(.primary.opacity(0.09)))
    }
}
