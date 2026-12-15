import XCTest
@testable import KeyboardCleaner

final class ChordDetectorTests: XCTestCase {
    private let grave = Key.grave.code
    private let delete = Key.delete.code
    private let leftShift = Key.leftShift.code
    private let rightShift: UInt16 = 60
    private let command: UInt16 = 55
    private let letterA: UInt16 = 0

    private var detector = ChordDetector(chord: .default)

    override func setUp() {
        super.setUp()
        detector = ChordDetector(chord: .default)
    }

    // MARK: Completing the chord

    func testChordTogglesWithoutLettingItsKeysThrough() {
        XCTAssertEqual(detector.modifierChanged(leftShift, flagIsSet: true), .pass)
        XCTAssertEqual(detector.keyDown(grave), .hold)
        XCTAssertEqual(detector.keyDown(delete), .toggle)
    }

    func testEitherTypingKeyCanComeFirst() {
        XCTAssertEqual(detector.modifierChanged(leftShift, flagIsSet: true), .pass)
        XCTAssertEqual(detector.keyDown(delete), .hold)
        XCTAssertEqual(detector.keyDown(grave), .toggle)
    }

    func testChordTogglesWhenShiftComesLast() {
        XCTAssertEqual(detector.keyDown(delete), .pass)
        XCTAssertEqual(detector.keyDown(grave), .pass)
        XCTAssertEqual(detector.modifierChanged(leftShift, flagIsSet: true), .toggle)
    }

    func testPartialChordDoesNotToggle() {
        XCTAssertEqual(detector.modifierChanged(leftShift, flagIsSet: true), .pass)
        XCTAssertEqual(detector.keyDown(delete), .hold)
        XCTAssertEqual(detector.keyUp(delete), .releaseHeld)
        XCTAssertEqual(detector.keyDown(grave), .hold)
    }

    func testOtherKeysPass() {
        XCTAssertEqual(detector.keyDown(letterA), .pass)
        XCTAssertEqual(detector.keyUp(letterA), .pass)
    }

    func testRightShiftDoesNotCountAsLeftShift() {
        XCTAssertEqual(detector.modifierChanged(rightShift, flagIsSet: true), .pass)
        XCTAssertEqual(detector.keyDown(grave), .pass)
        XCTAssertEqual(detector.keyDown(delete), .pass)
    }

    // MARK: Holding keys back

    func testKeysAreNotHeldWithoutShift() {
        XCTAssertEqual(detector.keyDown(grave), .pass)
        XCTAssertEqual(detector.keyUp(grave), .pass)
    }

    func testHeldKeyIsReleasedWhenItComesUp() {
        holdGrave()

        XCTAssertEqual(detector.keyUp(grave), .releaseHeld)
    }

    func testHeldKeyIsReleasedWhenShiftComesUp() {
        holdGrave()

        XCTAssertEqual(detector.modifierChanged(leftShift, flagIsSet: false), .releaseHeld)
        XCTAssertEqual(detector.keyUp(grave), .pass)
    }

    func testHeldKeyIsReleasedByAnotherKey() {
        holdGrave()

        XCTAssertEqual(detector.keyDown(letterA), .releaseHeld)
        XCTAssertEqual(detector.keyUp(grave), .pass)
    }

    func testHeldKeyIsReleasedByAnotherModifier() {
        holdGrave()

        XCTAssertEqual(detector.modifierChanged(command, flagIsSet: true), .releaseHeld)
    }

    func testHeldKeyIsReleasedWhenItRepeats() {
        holdGrave()

        XCTAssertEqual(detector.keyDown(grave), .releaseHeld)
        XCTAssertEqual(detector.keyDown(grave), .pass)
    }

    func testOtherKeysComingUpLeaveHeldKeysAlone() {
        holdGrave()

        XCTAssertEqual(detector.keyUp(letterA), .pass)
        XCTAssertEqual(detector.keyDown(delete), .toggle)
    }

    func testKeyThatCannotBeHeldStillCompletesTheChord() {
        _ = detector.modifierChanged(leftShift, flagIsSet: true)

        XCTAssertEqual(detector.keyDown(grave, canHold: false), .pass)
        XCTAssertEqual(detector.keyDown(delete), .toggle)
    }

    // MARK: After the chord fires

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
        XCTAssertEqual(detector.keyDown(grave), .hold)
        XCTAssertEqual(detector.keyDown(delete), .toggle)
    }

    func testPressingOneKeyAgainWhileHoldingTheRestToggles() {
        completeChord()

        XCTAssertEqual(detector.keyUp(delete), .swallow)
        XCTAssertEqual(detector.keyDown(delete), .toggle)
    }

    // MARK: Keeping track of keys

    func testLeftShiftReleaseIsDetectedWhileRightShiftIsHeld() {
        _ = detector.modifierChanged(rightShift, flagIsSet: true)
        _ = detector.modifierChanged(leftShift, flagIsSet: true)

        // The shift flag stays set because right shift is still down.
        _ = detector.modifierChanged(leftShift, flagIsSet: true)

        XCTAssertFalse(detector.isPressed(leftShift))
        XCTAssertEqual(detector.keyDown(grave), .pass)
        XCTAssertEqual(detector.keyDown(delete), .pass)
    }

    func testIsPressedFollowsChordKeys() {
        XCTAssertFalse(detector.isPressed(leftShift))

        _ = detector.modifierChanged(leftShift, flagIsSet: true)
        XCTAssertTrue(detector.isPressed(leftShift))

        _ = detector.modifierChanged(leftShift, flagIsSet: false)
        XCTAssertFalse(detector.isPressed(leftShift))
    }

    func testResetForgetsEverything() {
        holdGrave()

        detector.reset()

        XCTAssertFalse(detector.isPressed(leftShift))
        XCTAssertEqual(detector.keyUp(grave), .pass)
        XCTAssertEqual(detector.keyDown(delete), .pass)
    }

    // MARK: Helpers

    private func holdGrave() {
        _ = detector.modifierChanged(leftShift, flagIsSet: true)
        _ = detector.keyDown(grave)
    }

    private func completeChord() {
        holdGrave()
        _ = detector.keyDown(delete)
    }

    private func releaseChord() {
        _ = detector.keyUp(delete)
        _ = detector.keyUp(grave)
        _ = detector.modifierChanged(leftShift, flagIsSet: false)
    }
}
