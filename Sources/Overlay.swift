import AppKit
import SwiftUI

@MainActor
final class FloatingPanel: NSPanel {
    private unowned let model: AppModel
    init(model: AppModel) {
        self.model = model
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        level = .floating
        isFloatingPanel = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        backgroundColor = .clear
        hasShadow = false
        isOpaque = false
        isMovable = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        contentView = NSHostingView(rootView: Indicator(model: model))
        sharingType = .none
    }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func show() {
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        guard let area = screen?.visibleFrame else { return }
        let recovery = model.phase == .recovery
        ignoresMouseEvents = !recovery
        let width: CGFloat = recovery ? 430 : (model.phase == .notice ? 400 : 240)
        let height: CGFloat = recovery ? 140 : (model.phase == .notice ? 96 : 82)
        setFrame(NSRect(x: area.midX - width / 2, y: area.minY + 24, width: width, height: height),
                 display: true)
        orderFrontRegardless()
    }
}

@MainActor
private struct Indicator: View {
    @ObservedObject var model: AppModel
    private let aqua = Color(red: 0.28, green: 0.89, blue: 0.74)
    var body: some View {
        Group {
            switch model.phase {
            case .idle: EmptyView()
            case .listening:
                HStack(spacing: 12) {
                    Circle().fill(Color(red: 1, green: 0.38, blue: 0.37)).frame(width: 8, height: 8)
                    HStack(spacing: 2) {
                        ForEach(model.meter.indices, id: \.self) { index in
                            Capsule().fill(aqua)
                                .frame(width: 2.5, height: 3 + 23 * CGFloat(model.meter[index]))
                        }
                    }.frame(height: 26).animation(.linear(duration: 0.065), value: model.meter)
                    TimelineView(.periodic(from: model.started, by: 1)) { context in
                        let seconds = max(0, Int(context.date.timeIntervalSince(model.started)))
                        Text(String(format: "%d:%02d", seconds / 60, seconds % 60))
                            .monospacedDigit().font(.system(size: 12, weight: .medium))
                    }
                }.padding(.horizontal, 16).frame(height: 46).capsuleStyle()
            case .processing:
                HStack(spacing: 9) {
                    ProgressView().controlSize(.small)
                    Text("Transcribing…").fontWeight(.medium)
                }.padding(.horizontal, 18).frame(height: 46).capsuleStyle()
            case .notice:
                Text(model.message).multilineTextAlignment(.center).lineLimit(3)
                    .padding(.vertical, 12).padding(.horizontal, 24).capsuleStyle()
            case .recovery:
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Couldn’t insert here").font(.headline)
                        Spacer()
                        Button("Dismiss") { model.cancel(silent: true) }.buttonStyle(.plain)
                        Button("Copy") { model.copyResult() }.buttonStyle(.borderedProminent).tint(.indigo)
                    }
                    Text(model.pendingText ?? "").lineLimit(2).foregroundStyle(.white.opacity(0.85))
                    Text("Clears in one minute").font(.caption).foregroundStyle(.secondary)
                }.padding(15).frame(width: 390).capsuleStyle()
            }
        }
        .foregroundStyle(.white).preferredColorScheme(.dark)
        .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private extension View {
    func capsuleStyle() -> some View {
        self.background(Color(red: 0.085, green: 0.082, blue: 0.13).opacity(0.97),
                        in: RoundedRectangle(cornerRadius: 23, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 23, style: .continuous).stroke(.white.opacity(0.15)))
            .shadow(color: .black.opacity(0.24), radius: 8, y: 3)
    }
}
