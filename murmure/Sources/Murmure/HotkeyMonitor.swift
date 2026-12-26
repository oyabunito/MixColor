import AppKit
import MurmureCore

/// Écoute la touche de dictée dans toutes les applis (nécessite l'autorisation Accessibilité).
final class HotkeyMonitor {
    var onAction: ((HotkeyMachine.Action) -> Void)?

    private var machine = HotkeyMachine(tapLocks: Settings.hotkey.isCombination)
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
        machine = HotkeyMachine(tapLocks: Settings.hotkey.isCombination)
        isDown = false
    }

    private func receive(_ event: NSEvent) {
        if event.type == .keyDown {
            // Les flèches et F1-F12 portent le drapeau fn, mais seul flagsChanged change l'état.
            send(event.keyCode == 53 ? .escape : .otherKey)
            return
        }
        let hotkey = Settings.hotkey
        let extra = hotkey.hasExtraModifier(event.modifierFlags)
        let down = hotkey.isDown(event.modifierFlags)
        if down != isDown {
            isDown = down
            if !down { send(.release) } else if !extra { send(.press) }
        } else if down, extra {
            send(.otherKey)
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
