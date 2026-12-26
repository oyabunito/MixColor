import Foundation

enum HotkeyChoice: String, CaseIterable {
    case rightCommand, rightOption, fn

    var title: String {
        switch self {
        case .rightCommand: return "⌘ droite"
        case .rightOption: return "⌥ droite"
        case .fn: return "fn / 🌐"
        }
    }
    var keyCode: UInt16 {
        switch self {
        case .rightCommand: return 54
        case .rightOption: return 61
        case .fn: return 63
        }
    }
    /// Bit propre à la touche (distingue la droite de la gauche).
    var flagMask: UInt {
        switch self {
        case .rightCommand: return 0x10
        case .rightOption: return 0x40
        case .fn: return 0x800000
        }
    }
}

enum Settings {
    private static let defaults = UserDefaults.standard

    static var hotkey: HotkeyChoice {
        get { defaults.string(forKey: "hotkey").flatMap(HotkeyChoice.init) ?? .rightCommand }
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
