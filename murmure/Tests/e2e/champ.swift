// Fenêtre de texte minimale. Écrit son contenu dans le fichier donné en argument.
import AppKit

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let edit = NSMenu(title: "Édition")
edit.addItem(withTitle: "Coller", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
let bar = NSMenu()
bar.addItem(NSMenuItem())
let item = NSMenuItem()
item.submenu = edit
bar.addItem(item)
app.mainMenu = bar

let view = NSTextView(frame: NSRect(x: 0, y: 0, width: 600, height: 300))
let window = NSWindow(contentRect: view.frame, styleMask: [.titled], backing: .buffered, defer: false)
window.contentView = view
window.center()
window.makeKeyAndOrderFront(nil)
window.makeFirstResponder(view)
app.activate(ignoringOtherApps: true)

Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { _ in
    try? view.string.write(toFile: CommandLine.arguments[1], atomically: true, encoding: .utf8)
}
app.run()
