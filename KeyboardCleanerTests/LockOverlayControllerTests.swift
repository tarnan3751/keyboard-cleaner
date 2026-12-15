import AppKit
import XCTest
@testable import KeyboardCleaner

final class LockOverlayControllerTests: XCTestCase {
    private var unlockRequests = 0

    private lazy var controller = LockOverlayController(chord: .default) { [unowned self] in
        self.unlockRequests += 1
    }

    override func tearDown() {
        controller.update(isLocked: false)
        super.tearDown()
    }

    func testCoversEveryScreenWhileLocked() {
        controller.update(isLocked: true)

        XCTAssertFalse(controller.panels.isEmpty)
        XCTAssertEqual(controller.panels.map(\.frame), NSScreen.screens.map(\.frame))
        XCTAssertTrue(controller.panels.allSatisfy { $0.isVisible && $0.level == .screenSaver })
    }

    func testRemovesTheOverlayWhenUnlocked() {
        controller.update(isLocked: true)
        let panels = controller.panels

        controller.update(isLocked: false)

        XCTAssertTrue(controller.panels.isEmpty)
        XCTAssertTrue(panels.allSatisfy { !$0.isVisible })
    }

    func testLockingTwiceKeepsOneOverlayPerScreen() {
        controller.update(isLocked: true)
        controller.update(isLocked: true)

        XCTAssertEqual(controller.panels.count, NSScreen.screens.count)
    }

    func testShowsTheShortcut() throws {
        controller.update(isLocked: true)

        let overlay = try XCTUnwrap(controller.panels.first?.contentView)
        let labels = overlay.descendants(ofType: NSTextField.self).map(\.stringValue)

        XCTAssertTrue(labels.contains("Keyboard Locked"))
        XCTAssertTrue(labels.contains("Press Left Shift + ~ + Delete to unlock"))
    }

    func testUnlockButtonAsksToUnlock() throws {
        controller.update(isLocked: true)

        let overlay = try XCTUnwrap(controller.panels.first?.contentView)
        let button = try XCTUnwrap(overlay.descendants(ofType: NSButton.self).first)
        button.performClick(nil)

        XCTAssertEqual(unlockRequests, 1)
    }
}

private extension NSView {
    func descendants<T: NSView>(ofType type: T.Type) -> [T] {
        subviews.flatMap { subview in
            [subview as? T].compactMap { $0 } + subview.descendants(ofType: type)
        }
    }
}
