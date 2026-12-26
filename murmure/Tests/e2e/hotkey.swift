// Simule un appui sur Ctrl + Windows (⌃⌘). Argument : durée en secondes.
import ApplicationServices
import Foundation

let duration = Double(CommandLine.arguments[1])!
let control: CGEventFlags = [.maskControl], both: CGEventFlags = [.maskControl, .maskCommand]
print("accessibilité :", AXIsProcessTrusted())

func send(_ key: CGKeyCode, _ flags: CGEventFlags, down: Bool) {
    let event = CGEvent(keyboardEventSource: CGEventSource(stateID: .hidSystemState), virtualKey: key, keyDown: down)!
    event.type = .flagsChanged
    event.flags = flags
    event.post(tap: .cghidEventTap)
    usleep(20_000)
}
send(59, control, down: true)
send(55, both, down: true)
usleep(UInt32(duration * 1_000_000))
send(55, control, down: false)
send(59, [], down: false)
