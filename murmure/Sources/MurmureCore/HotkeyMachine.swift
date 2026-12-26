import Foundation

/// Décide quoi faire selon les appuis sur la touche de dictée.
/// - Maintenir puis relâcher : dicte puis transcrit.
/// - Appui bref (ou double appui, selon `tapLocks`) : mains libres, jusqu'au prochain appui.
/// - Autre touche pendant le maintien : c'était un raccourci clavier, on annule.
public struct HotkeyMachine {
    public enum Event { case press, release, otherKey, escape, tapTimeout }
    public enum Action: Equatable { case none, start, finish, cancel, lock, waitForSecondTap }
    enum State { case idle, holding(since: TimeInterval), awaitingSecondTap, locked }

    public static let tapDuration: TimeInterval = 0.35
    /// Vrai : un appui bref suffit pour passer en mains libres. Réservé aux combinaisons,
    /// une touche seule étant trop facile à toucher par accident.
    public var tapLocks: Bool
    var state: State = .idle

    public init(tapLocks: Bool = false) { self.tapLocks = tapLocks }

    public mutating func handle(_ event: Event, at now: TimeInterval) -> Action {
        switch (state, event) {
        case (.idle, .press):
            state = .holding(since: now)
            return .start
        case (.holding(let since), .release):
            if now - since < Self.tapDuration {
                if tapLocks {
                    state = .locked
                    return .lock
                }
                state = .awaitingSecondTap
                return .waitForSecondTap
            }
            state = .idle
            return .finish
        case (.awaitingSecondTap, .press):
            state = .locked
            return .lock
        case (.locked, .press):
            state = .idle
            return .finish
        case (.holding, .otherKey), (.awaitingSecondTap, .otherKey),
             (.awaitingSecondTap, .tapTimeout),
             (.holding, .escape), (.awaitingSecondTap, .escape), (.locked, .escape):
            state = .idle
            return .cancel
        default:
            return .none
        }
    }
}
