import Foundation

/// Décide quoi faire selon les appuis sur la touche de dictée.
/// - Maintenir puis relâcher : dicte puis transcrit.
/// - Double appui : dictée mains libres, jusqu'au prochain appui.
/// - Autre touche pendant le maintien : c'était un raccourci clavier, on annule.
public struct HotkeyMachine {
    public enum Event { case press, release, otherKey, escape, tapTimeout }
    public enum Action: Equatable { case none, start, finish, cancel, lock, waitForSecondTap }
    enum State { case idle, holding(since: TimeInterval), awaitingSecondTap, locked }

    public static let tapDuration: TimeInterval = 0.3
    var state: State = .idle

    public init() {}

    public mutating func reset() { state = .idle }

    public mutating func handle(_ event: Event, at now: TimeInterval) -> Action {
        switch (state, event) {
        case (.idle, .press):
            state = .holding(since: now)
            return .start
        case (.holding(let since), .release):
            if now - since < Self.tapDuration {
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
