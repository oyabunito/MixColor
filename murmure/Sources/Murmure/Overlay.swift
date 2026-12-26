import SwiftUI

final class OverlayModel: ObservableObject {
    enum Phase: Equatable { case recording(locked: Bool), transcribing, message(String) }
    static let barCount = 22

    @Published var phase: Phase = .transcribing
    @Published var levels = [CGFloat](repeating: 0, count: OverlayModel.barCount)

    func push(_ rms: Float) {
        // Échelle en décibels : -50 dB → 0, -15 dB → 1.
        let db = 20 * log10(max(rms, 0.00001))
        levels.removeFirst()
        levels.append(CGFloat(min(max((db + 50) / 35, 0), 1)))
    }
}

struct OverlayView: View {
    @ObservedObject var model: OverlayModel

    var body: some View {
        HStack(spacing: 8) {
            switch model.phase {
            case .recording(let locked):
                Image(systemName: locked ? "lock.fill" : "mic.fill")
                    .foregroundColor(.red)
                HStack(spacing: 2.5) {
                    ForEach(0..<OverlayModel.barCount, id: \.self) { index in
                        Capsule().fill(Color.white)
                            .frame(width: 3, height: 3 + 19 * model.levels[index])
                    }
                }
                .animation(.linear(duration: 0.08), value: model.levels)
            case .transcribing:
                ProgressView().controlSize(.small).colorScheme(.dark)
                Text("Transcription…")
            case .message(let text):
                Text(text)
            }
        }
        .font(.system(size: 13, weight: .medium))
        .foregroundColor(.white)
        .padding(.horizontal, 16)
        .frame(height: 38)
        .background(Capsule().fill(Color.black.opacity(0.88)))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.15)))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Pastille flottante en bas de l'écran. Ne prend jamais le focus.
final class Overlay {
    let model = OverlayModel()
    private let panel: NSPanel
    private var hideTimer: DispatchWorkItem?

    init() {
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 520, height: 60),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.contentView = NSHostingView(rootView: OverlayView(model: model))
    }

    func show(_ phase: OverlayModel.Phase) {
        hideTimer?.cancel()
        if case .recording(locked: false) = phase {
            model.levels = [CGFloat](repeating: 0, count: OverlayModel.barCount)
        }
        model.phase = phase
        // Écran où se trouve la souris.
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        if let area = screen?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: area.midX - panel.frame.width / 2, y: area.minY + 24))
        }
        panel.orderFrontRegardless()
        if case .message = phase {
            let timer = DispatchWorkItem { [weak self] in self?.hide() }
            hideTimer = timer
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: timer)
        }
    }

    func hide() {
        hideTimer?.cancel()
        panel.orderOut(nil)
    }
}
