import AppKit
import MurmureCore

/// Écoute la touche de dictée dans toutes les applis (nécessite l'autorisation Accessibilité).
final class HotkeyMonitor {
    var onAction: ((HotkeyMachine.Action) -> Void)?

    private var machine = HotkeyMachine()
    private var monitors: [Any] = []
    private var isDown = false
    private var tapTimer: DispatchWorkItem?

    func start() {
        stop()
        let mask: NSEvent.EventTypeMask = [.flagsChanged, .keyDown]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] in self?.receive($0) }) {
            monitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] event in
            self?.receive(event)
            return event
        }) {
            monitors.append(local)
        }
    }

    func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        reset()
    }

    func reset() {
        tapTimer?.cancel()
        machine.reset()
        isDown = false
    }

    private func receive(_ event: NSEvent) {
        let hotkey = Settings.hotkey
        if event.type == .keyDown {
            send(event.keyCode == 53 ? .escape : .otherKey)
        } else if event.keyCode == hotkey.keyCode {
            let down = event.modifierFlags.rawValue & hotkey.flagMask != 0
            guard down != isDown else { return }
            isDown = down
            send(down ? .press : .release)
        }
    }

    private func send(_ event: HotkeyMachine.Event) {
        let action = machine.handle(event, at: ProcessInfo.processInfo.systemUptime)
        if action != .none { tapTimer?.cancel() }
        if action == .waitForSecondTap {
            let timer = DispatchWorkItem { [weak self] in self?.send(.tapTimeout) }
            tapTimer = timer
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: timer)
        }
        if action != .none { onAction?(action) }
    }
}
