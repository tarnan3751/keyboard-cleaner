import XCTest
@testable import KeyboardCleaner

final class KeyChordTests: XCTestCase {
    func testDefaultChordIsGraveLeftShiftDelete() {
        XCTAssertEqual(KeyChord.default.keyCodes, [50, 51, 56])
    }

    func testDescriptionListsTheKeysInOrder() {
        XCTAssertEqual(KeyChord.default.description, "~ + Left Shift + Delete")
    }
}
