import AppKit

enum HotkeyChoice: String, CaseIterable {
    case controlCommand, rightCommand, rightOption, fn

    var title: String {
        switch self {
        case .controlCommand: return "Ctrl + Windows (⌃⌘)"
        case .rightCommand: return "⌘ droite"
        case .rightOption: return "Alt Gr (⌥ droite)"
        case .fn: return "fn / 🌐"
        }
    }

    var isCombination: Bool { self == .controlCommand }

    var hint: String {
        isCombination
            ? "\(title) : maintenir, ou appui bref pour allumer / éteindre"
            : "\(title) : maintenir, ou double appui pour les mains libres"
    }

    /// Bits propres à chaque touche (distinguent la droite de la gauche).
    func isDown(_ flags: NSEvent.ModifierFlags) -> Bool {
        switch self {
        case .controlCommand: return flags.contains([.control, .command])
        case .rightCommand: return flags.rawValue & 0x10 != 0
        case .rightOption: return flags.rawValue & 0x40 != 0
        case .fn: return flags.contains(.function)
        }
    }

    /// Une autre touche de modification est enfoncée : c'est un raccourci, pas une dictée.
    func hasExtraModifier(_ flags: NSEvent.ModifierFlags) -> Bool {
        let own: NSEvent.ModifierFlags
        switch self {
        case .controlCommand: own = [.control, .command]
        case .rightCommand: own = .command
        case .rightOption: own = .option
        case .fn: own = []
        }
        return !flags.intersection([.control, .command, .option, .shift]).subtracting(own).isEmpty
    }
}

enum Settings {
    private static let defaults = UserDefaults.standard

    static var hotkey: HotkeyChoice {
        get { defaults.string(forKey: "hotkey").flatMap(HotkeyChoice.init) ?? .controlCommand }
        set { defaults.set(newValue.rawValue, forKey: "hotkey") }
    }
    static var model: WhisperModel {
        get { WhisperModel.find(defaults.string(forKey: "model")) ?? .recommended }
        set { defaults.set(newValue.id, forKey: "model") }
    }
    /// Code de langue Whisper, ou « auto ».
    static var language: String {
        get { defaults.string(forKey: "language") ?? "fr" }
        set { defaults.set(newValue, forKey: "language") }
    }
    static var vocabulary: String {
        get { defaults.string(forKey: "vocabulary") ?? "" }
        set { defaults.set(newValue, forKey: "vocabulary") }
    }
    static var removeFillers: Bool {
        get { defaults.object(forKey: "removeFillers") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "removeFillers") }
    }
}
