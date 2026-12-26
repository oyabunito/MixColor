import XCTest
@testable import MurmureCore

final class TextCleanerTests: XCTestCase {
    func testFillers() {
        XCTAssertEqual(TextCleaner.clean(" Euh, je veux un café."), "Je veux un café.")
        XCTAssertEqual(TextCleaner.clean("Je voudrais, euh, un café."), "Je voudrais un café.")
        XCTAssertEqual(TextCleaner.clean("À demain. Euh... oui, voilà."), "À demain. Oui, voilà.")
        XCTAssertEqual(TextCleaner.clean("Un café, euh."), "Un café.")
        XCTAssertEqual(TextCleaner.clean("Euh."), "")
        XCTAssertEqual(TextCleaner.clean("Euh, oui.", removeFillers: false), "Euh, oui.")
    }

    func testKeepsRealWords() {
        for text in ["Un humain heureux à neuf heures.", "Ça va ? Oui !", "Ça coûte 3,50 euros.", "Merci."] {
            XCTAssertEqual(TextCleaner.clean(text), text)
        }
    }

    func testHallucinations() {
        XCTAssertEqual(TextCleaner.clean("Sous-titres réalisés par la communauté d'Amara.org"), "")
        XCTAssertEqual(TextCleaner.clean("Sous-titrage ST' 501"), "")
        XCTAssertEqual(TextCleaner.clean("Merci d’avoir regardé cette vidéo !"), "")
        XCTAssertEqual(TextCleaner.clean("[Musique]"), "")
        XCTAssertEqual(TextCleaner.clean("Ajoute des sous-titres à la vidéo."), "Ajoute des sous-titres à la vidéo.")
    }
}

final class HotkeyMachineTests: XCTestCase {
    func testHold() {
        var m = HotkeyMachine()
        XCTAssertEqual(m.handle(.press, at: 0), .start)
        XCTAssertEqual(m.handle(.release, at: 2), .finish)
    }

    func testDoubleTapLocksUntilNextPress() {
        var m = HotkeyMachine()
        XCTAssertEqual(m.handle(.press, at: 0), .start)
        XCTAssertEqual(m.handle(.release, at: 0.1), .waitForSecondTap)
        XCTAssertEqual(m.handle(.press, at: 0.2), .lock)
        XCTAssertEqual(m.handle(.release, at: 0.3), .none)
        XCTAssertEqual(m.handle(.otherKey, at: 1), .none)
        XCTAssertEqual(m.handle(.press, at: 9), .finish)
        XCTAssertEqual(m.handle(.release, at: 9.1), .none)
    }

    func testSingleTapTogglesWithCombination() {
        var m = HotkeyMachine(tapLocks: true)
        XCTAssertEqual(m.handle(.press, at: 0), .start)
        XCTAssertEqual(m.handle(.release, at: 0.2), .lock)
        XCTAssertEqual(m.handle(.otherKey, at: 3), .none)
        XCTAssertEqual(m.handle(.press, at: 9), .finish)
        XCTAssertEqual(m.handle(.release, at: 9.1), .none)
        // Maintenue, la combinaison se termine au relâchement.
        XCTAssertEqual(m.handle(.press, at: 20), .start)
        XCTAssertEqual(m.handle(.release, at: 22), .finish)
        // ⌃⌘F reste un raccourci normal.
        XCTAssertEqual(m.handle(.press, at: 30), .start)
        XCTAssertEqual(m.handle(.otherKey, at: 30.1), .cancel)
        XCTAssertEqual(m.handle(.release, at: 30.2), .none)
    }

    func testCancellations() {
        var m = HotkeyMachine()
        _ = m.handle(.press, at: 0)
        XCTAssertEqual(m.handle(.otherKey, at: 0.1), .cancel)
        XCTAssertEqual(m.handle(.release, at: 1), .none)
        _ = m.handle(.press, at: 2)
        _ = m.handle(.release, at: 2.1)
        XCTAssertEqual(m.handle(.tapTimeout, at: 2.5), .cancel)
        XCTAssertEqual(m.handle(.escape, at: 3), .none)
    }
}

final class AudioGateTests: XCTestCase {
    func testSilenceAndSound() {
        XCTAssertFalse(AudioGate.containsSound([Float](repeating: 0, count: 16000)))
        XCTAssertTrue(AudioGate.containsSound((0..<16000).map { sin(Float($0) * 0.1) * 0.1 }))
    }
}
