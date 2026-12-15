import XCTest
@testable import KeyboardCleaner

final class ChordDetectorTests: XCTestCase {
    private let grave = Key.grave.code
    private let delete = Key.delete.code
    private let leftShift = Key.leftShift.code
    private let rightShift: UInt16 = 60
    private let letterA: UInt16 = 0

    private var detector = ChordDetector(chord: .default)

    override func setUp() {
        super.setUp()
        detector = ChordDetector(chord: .default)
    }

    func testCompletingTheChordToggles() {
        XCTAssertEqual(detector.modifierChanged(leftShift, flagIsSet: true), .pass)
        XCTAssertEqual(detector.keyDown(grave), .pass)
        XCTAssertEqual(detector.keyDown(delete), .toggle)
    }

    func testKeyOrderDoesNotMatter() {
        XCTAssertEqual(detector.keyDown(delete), .pass)
        XCTAssertEqual(detector.keyDown(grave), .pass)
        XCTAssertEqual(detector.modifierChanged(leftShift, flagIsSet: true), .toggle)
    }

    func testPartialChordDoesNotToggle() {
        XCTAssertEqual(detector.modifierChanged(leftShift, flagIsSet: true), .pass)
        XCTAssertEqual(detector.keyDown(delete), .pass)
        XCTAssertEqual(detector.keyUp(delete), .pass)
        XCTAssertEqual(detector.keyDown(grave), .pass)
    }

    func testOtherKeysAreIgnored() {
        XCTAssertEqual(detector.keyDown(letterA), .pass)
        XCTAssertEqual(detector.keyUp(letterA), .pass)
    }

    func testRightShiftDoesNotCompleteTheChord() {
        XCTAssertEqual(detector.modifierChanged(rightShift, flagIsSet: true), .pass)
        XCTAssertEqual(detector.keyDown(grave), .pass)
        XCTAssertEqual(detector.keyDown(delete), .pass)
    }

    func testKeyRepeatDoesNotToggleAgain() {
        completeChord()

        XCTAssertEqual(detector.keyDown(delete), .swallow)
        XCTAssertEqual(detector.keyDown(delete), .swallow)
    }

    func testChordKeysAreSwallowedUntilAllAreReleased() {
        completeChord()

        XCTAssertEqual(detector.keyUp(delete), .swallow)
        XCTAssertEqual(detector.keyDown(grave), .swallow)
        XCTAssertEqual(detector.keyUp(grave), .swallow)
        XCTAssertEqual(detector.modifierChanged(leftShift, flagIsSet: false), .swallow)

        XCTAssertEqual(detector.keyDown(grave), .pass)
    }

    func testChordTogglesAgainAfterRelease() {
        completeChord()
        releaseChord()

        XCTAssertEqual(detector.modifierChanged(leftShift, flagIsSet: true), .pass)
        XCTAssertEqual(detector.keyDown(grave), .pass)
        XCTAssertEqual(detector.keyDown(delete), .toggle)
    }

    func testPressingOneKeyAgainWhileHoldingTheRestToggles() {
        completeChord()

        XCTAssertEqual(detector.keyUp(delete), .swallow)
        XCTAssertEqual(detector.keyDown(delete), .toggle)
    }

    func testLeftShiftReleaseIsDetectedWhileRightShiftIsHeld() {
        _ = detector.modifierChanged(rightShift, flagIsSet: true)
        _ = detector.modifierChanged(leftShift, flagIsSet: true)

        // The shift flag stays set because right shift is still down.
        _ = detector.modifierChanged(leftShift, flagIsSet: true)

        XCTAssertEqual(detector.keyDown(grave), .pass)
        XCTAssertEqual(detector.keyDown(delete), .pass)
    }

    func testResetForgetsHeldKeys() {
        _ = detector.modifierChanged(leftShift, flagIsSet: true)
        _ = detector.keyDown(grave)

        detector.reset()

        XCTAssertEqual(detector.keyDown(delete), .pass)
    }

    private func completeChord() {
        _ = detector.modifierChanged(leftShift, flagIsSet: true)
        _ = detector.keyDown(grave)
        _ = detector.keyDown(delete)
    }

    private func releaseChord() {
        _ = detector.keyUp(delete)
        _ = detector.keyUp(grave)
        _ = detector.modifierChanged(leftShift, flagIsSet: false)
    }
}
