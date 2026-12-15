import CoreGraphics
import XCTest
@testable import KeyboardCleaner

final class LockViewModelTests: XCTestCase {
    private var monitor = FakeKeyboardMonitor()
    private var viewModel = LockViewModel(monitor: FakeKeyboardMonitor())

    override func setUp() {
        super.setUp()
        monitor = FakeKeyboardMonitor()
        viewModel = LockViewModel(monitor: monitor)
    }

    func testStartsUnlocked() {
        XCTAssertFalse(viewModel.isLocked)
        XCTAssertFalse(viewModel.keyboardMonitorShouldBlockInput(monitor))
    }

    func testBecomesTheMonitorsDelegate() {
        XCTAssertTrue(monitor.delegate === viewModel)
    }

    func testStartReportsWhetherTheMonitorStarted() {
        XCTAssertTrue(viewModel.start())

        monitor.canStart = false

        XCTAssertFalse(viewModel.start())
    }

    func testChordLocksAndBlocksInput() {
        viewModel.keyboardMonitorDidDetectChord(monitor)

        XCTAssertTrue(viewModel.isLocked)
        XCTAssertTrue(viewModel.keyboardMonitorShouldBlockInput(monitor))
    }

    func testSecondChordUnlocks() {
        viewModel.keyboardMonitorDidDetectChord(monitor)
        viewModel.keyboardMonitorDidDetectChord(monitor)

        XCTAssertFalse(viewModel.isLocked)
        XCTAssertFalse(viewModel.keyboardMonitorShouldBlockInput(monitor))
    }

    func testStoppingUnlocksAndStopsTheMonitor() {
        viewModel.toggleLock()

        viewModel.stop()

        XCTAssertFalse(viewModel.isLocked)
        XCTAssertTrue(monitor.isStopped)
    }

    func testPassesOnKeyEventsThatReachedTheApp() throws {
        let event = try XCTUnwrap(CGEvent(keyboardEventSource: nil, virtualKey: 50, keyDown: true))

        viewModel.keyEventReachedApp(event)

        XCTAssertEqual(monitor.receivedEvents.count, 1)
    }

    func testReportsEveryStateChange() {
        var states: [Bool] = []
        viewModel.onStateChange = { states.append($0) }

        viewModel.toggleLock()
        viewModel.toggleLock()

        XCTAssertEqual(states, [true, false])
    }
}

private final class FakeKeyboardMonitor: KeyboardMonitoring {
    weak var delegate: KeyboardMonitorDelegate?
    var canStart = true
    private(set) var isStopped = false
    private(set) var receivedEvents: [CGEvent] = []

    func start() -> Bool {
        canStart
    }

    func stop() {
        isStopped = true
    }

    func receive(_ event: CGEvent) {
        receivedEvents.append(event)
    }
}
