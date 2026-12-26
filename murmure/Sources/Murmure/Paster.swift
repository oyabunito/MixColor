import AppKit

enum Paster {
    /// Colle le texte dans l'appli active, puis restaure le presse-papiers.
    /// Attend que les touches du raccourci soient relâchées, sinon ⌘V deviendrait ⌃⌘V.
    static func paste(_ text: String, attempts: Int = 60) {
        let held = CGEventSource.flagsState(.combinedSessionState)
            .intersection([.maskCommand, .maskControl, .maskAlternate, .maskShift])
        if !held.isEmpty, attempts > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { paste(text, attempts: attempts - 1) }
            return
        }
        let board = NSPasteboard.general
        let saved = (board.pasteboardItems ?? []).map { item -> NSPasteboardItem in
            let copy = NSPasteboardItem()
            for type in item.types {
                if let data = item.data(forType: type) { copy.setData(data, forType: type) }
            }
            return copy
        }

        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        // Convention respectée par les gestionnaires de presse-papiers : ne pas archiver.
        item.setString("", forType: NSPasteboard.PasteboardType("org.nspasteboard.TransientType"))
        board.clearContents()
        board.writeObjects([item])
        let ours = board.changeCount

        let source = CGEventSource(stateID: .privateState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: down) // V
            event?.flags = .maskCommand
            event?.post(tap: .cghidEventTap)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            // Si l'utilisateur a copié autre chose entre-temps, on n'y touche pas.
            guard board.changeCount == ours else { return }
            board.clearContents()
            board.writeObjects(saved)
        }
    }
}
