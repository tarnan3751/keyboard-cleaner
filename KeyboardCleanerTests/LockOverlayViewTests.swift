import AppKit
import XCTest
@testable import KeyboardCleaner

/// The overlay only receives key presses when it had to take the keyboard
/// focus from a password field. These tests send it the events directly.
final class LockOverlayViewTests: XCTestCase {
    private let grave: UInt16 = 50
    private let delete: UInt16 = 51

    private var view = LockOverlayView(chord: .default, onUnlock: {})
    private var received: [String] = []
    private var releaseCount = 0

    override func setUp() {
        super.setUp()
        received = []
        releaseCount = 0
        view = LockOverlayView(chord: .default, onUnlock: {})
        view.onKeyEvent = { [unowned self] event in
            self.received.append("\(event.type == .keyDown ? "down" : "up") \(event.keyCode)")
        }
        view.onKeysReleased = { [unowned self] in
            self.releaseCount += 1
        }
    }

    func testAcceptsTheKeyboardFocus() {
        XCTAssertTrue(view.acceptsFirstResponder)
    }

    func testPassesOnKeyPressesAndReleases() throws {
        view.keyDown(with: try event(.keyDown, grave))
        view.keyUp(with: try event(.keyUp, grave))

        XCTAssertEqual(received, ["down 50", "up 50"])
    }

    func testReportsWhenTheLastKeyComesUp() throws {
        view.keyDown(with: try event(.keyDown, grave))
        view.keyDown(with: try event(.keyDown, delete))
        XCTAssertTrue(view.hasKeysDown)

        view.keyUp(with: try event(.keyUp, delete))
        XCTAssertTrue(view.hasKeysDown)
        XCTAssertEqual(releaseCount, 0)

        view.keyUp(with: try event(.keyUp, grave))
        XCTAssertFalse(view.hasKeysDown)
        XCTAssertEqual(releaseCount, 1)
    }

    private func event(_ type: NSEvent.EventType, _ keyCode: UInt16) throws -> NSEvent {
        try XCTUnwrap(
            NSEvent.keyEvent(
                with: type,
                location: .zero,
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                characters: "",
                charactersIgnoringModifiers: "",
                isARepeat: false,
                keyCode: keyCode
            )
        )
    }
}
