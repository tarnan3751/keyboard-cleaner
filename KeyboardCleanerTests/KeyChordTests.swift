import XCTest
@testable import KeyboardCleaner

final class KeyChordTests: XCTestCase {
    func testDefaultChordIsLeftShiftGraveDelete() {
        XCTAssertEqual(KeyChord.default.keyCodes, [50, 51, 56])
    }

    func testOnlyLeftShiftIsAModifier() {
        XCTAssertEqual(KeyChord.default.modifierKeyCodes, [56])
    }

    func testDescriptionListsTheKeysInOrder() {
        XCTAssertEqual(KeyChord.default.description, "Left Shift + ~ + Delete")
    }
}
