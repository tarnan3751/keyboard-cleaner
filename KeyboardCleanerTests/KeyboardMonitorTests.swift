import AppKit
import XCTest
@testable import KeyboardCleaner

/// Feeds events to the monitor the way the event tap would, without a tap.
final class KeyboardMonitorTests: XCTestCase {
    private let letterA: CGKeyCode = 0
    private let grave: CGKeyCode = 50
    private let delete: CGKeyCode = 51
    private let command: CGKeyCode = 55
    private let leftShift: CGKeyCode = 56

    private var monitor = KeyboardMonitor()
    private var delegate = MonitorDelegate()
    private var posted: [CGEvent] = []

    override func setUp() {
        super.setUp()
        monitor = KeyboardMonitor()
        delegate = MonitorDelegate()
        monitor.delegate = delegate
        posted = []
    }

    // MARK: Typing

    func testOrdinaryTypingPasses() throws {
        XCTAssertTrue(send(try key(letterA, down: true)))
        XCTAssertTrue(send(try key(letterA, down: false)))
        XCTAssertTrue(posted.isEmpty)
    }

    func testShiftedKeyArrivesOnceItIsReleased() throws {
        XCTAssertTrue(send(try modifier(leftShift, flags: .maskShift)))
        XCTAssertFalse(send(try key(grave, down: true, flags: .maskShift)))
        XCTAssertTrue(posted.isEmpty)

        XCTAssertTrue(send(try key(grave, down: false, flags: .maskShift)))
        XCTAssertEqual(posted.map(describe), ["down 50"])
        XCTAssertTrue(posted[0].flags.contains(.maskShift))
    }

    func testShiftedKeyArrivesBeforeTheNextKey() throws {
        XCTAssertTrue(send(try modifier(leftShift, flags: .maskShift)))
        XCTAssertFalse(send(try key(grave, down: true, flags: .maskShift)))

        XCTAssertTrue(send(try key(letterA, down: true, flags: .maskShift)))
        XCTAssertEqual(posted.map(describe), ["down 50"])
    }

    func testShortcutsAreNotDelayed() throws {
        let flags: CGEventFlags = [.maskShift, .maskCommand]

        XCTAssertTrue(send(try modifier(leftShift, flags: .maskShift)))
        XCTAssertTrue(send(try modifier(command, flags: flags)))
        XCTAssertTrue(send(try key(grave, down: true, flags: flags)))
        XCTAssertTrue(posted.isEmpty)
    }

    func testMissedShiftReleaseIsNoticed() throws {
        XCTAssertTrue(send(try modifier(leftShift, flags: .maskShift)))

        // Shift came up without the monitor seeing it. Keys typed afterwards
        // carry no shift flag, so they must not be mistaken for the chord.
        XCTAssertTrue(send(try key(grave, down: true)))
        XCTAssertTrue(send(try key(delete, down: true)))
        XCTAssertEqual(delegate.chordCount, 0)
        XCTAssertTrue(posted.isEmpty)
    }

    // MARK: Locking

    func testChordLocksWithoutTypingAnything() throws {
        XCTAssertTrue(send(try modifier(leftShift, flags: .maskShift)))
        XCTAssertFalse(send(try key(grave, down: true, flags: .maskShift)))
        XCTAssertFalse(send(try key(delete, down: true, flags: .maskShift)))

        XCTAssertEqual(delegate.chordCount, 1)
        // Apps saw shift go down, so they are told it came up.
        XCTAssertEqual(posted.map(describe), ["flags 56 up"])
    }

    func testKeysTypedBeforeShiftAreReleasedWhenLocking() throws {
        XCTAssertTrue(send(try key(grave, down: true)))
        XCTAssertTrue(send(try modifier(leftShift, flags: .maskShift)))
        XCTAssertFalse(send(try key(delete, down: true, flags: .maskShift)))

        XCTAssertEqual(delegate.chordCount, 1)
        XCTAssertEqual(posted.map(describe), ["up 50", "flags 56 up"])
    }

    func testNothingGetsThroughWhileLocked() throws {
        delegate.isLocked = true

        XCTAssertFalse(send(try key(letterA, down: true)))
        XCTAssertFalse(send(try key(letterA, down: false)))
        XCTAssertFalse(send(try modifier(command, flags: .maskCommand)))
        XCTAssertFalse(send(try modifier(leftShift, flags: .maskShift)))
        XCTAssertFalse(send(try key(grave, down: true, flags: .maskShift)))
        XCTAssertFalse(send(try key(grave, down: false, flags: .maskShift)))
        XCTAssertTrue(posted.isEmpty)
    }

    func testChordUnlocksWithoutPostingAnything() throws {
        delegate.isLocked = true

        XCTAssertFalse(send(try modifier(leftShift, flags: .maskShift)))
        XCTAssertFalse(send(try key(grave, down: true, flags: .maskShift)))
        XCTAssertFalse(send(try key(delete, down: true, flags: .maskShift)))

        XCTAssertEqual(delegate.chordCount, 1)
        XCTAssertFalse(delegate.isLocked)
        XCTAssertTrue(posted.isEmpty)

        XCTAssertFalse(send(try key(delete, down: false, flags: .maskShift)))
        XCTAssertFalse(send(try key(grave, down: false, flags: .maskShift)))
        XCTAssertFalse(send(try modifier(leftShift, flags: [])))
        XCTAssertTrue(send(try key(letterA, down: true)))
    }

    func testHeldKeyIsDroppedIfTheKeyboardGetsLockedMeanwhile() throws {
        XCTAssertTrue(send(try modifier(leftShift, flags: .maskShift)))
        XCTAssertFalse(send(try key(grave, down: true, flags: .maskShift)))

        delegate.isLocked = true

        XCTAssertFalse(send(try key(grave, down: false, flags: .maskShift)))
        XCTAssertTrue(posted.isEmpty)
    }

    func testMediaKeysAreBlockedOnlyWhileLocked() throws {
        let mediaKey = try XCTUnwrap(
            NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: (1 << 16) | (0xA << 8),
                data2: -1
            )?.cgEvent
        )

        XCTAssertTrue(send(mediaKey))

        delegate.isLocked = true

        XCTAssertFalse(send(mediaKey))
    }

    // MARK: Keys that bypass the tap

    func testShortcutUnlocksWhenItsKeysReachTheAppDirectly() throws {
        delegate.isLocked = true

        // With a password field in use, only shift still comes through the tap.
        XCTAssertFalse(send(try modifier(leftShift, flags: .maskShift)))
        monitor.receive(try key(grave, down: true, flags: .maskShift))
        monitor.receive(try key(delete, down: true, flags: .maskShift))

        XCTAssertEqual(delegate.chordCount, 1)
        XCTAssertFalse(delegate.isLocked)
        XCTAssertTrue(posted.isEmpty)
    }

    func testModifierChangesAreOnlyTakenFromTheTap() throws {
        delegate.isLocked = true

        monitor.receive(try modifier(leftShift, flags: .maskShift))
        monitor.receive(try key(grave, down: true, flags: .maskShift))
        monitor.receive(try key(delete, down: true, flags: .maskShift))

        XCTAssertEqual(delegate.chordCount, 0)
    }

    // MARK: Its own events

    func testEventsItPostedItselfAreLeftAlone() throws {
        XCTAssertTrue(send(try modifier(leftShift, flags: .maskShift)))
        XCTAssertFalse(send(try key(grave, down: true, flags: .maskShift)))
        XCTAssertTrue(send(try key(grave, down: false, flags: .maskShift)))

        let replayed = try XCTUnwrap(posted.first)

        // If the replayed press came back through the tap and were treated as
        // a new one, Delete would now complete the chord.
        XCTAssertTrue(send(replayed))
        XCTAssertFalse(send(try key(delete, down: true, flags: .maskShift)))
        XCTAssertEqual(delegate.chordCount, 0)
        XCTAssertEqual(posted.count, 1)
    }

    // MARK: Helpers

    private func send(_ event: CGEvent) -> Bool {
        monitor.process(event, type: event.type) { posted.append($0) }
    }

    private func key(_ code: CGKeyCode, down: Bool, flags: CGEventFlags = []) throws -> CGEvent {
        let event = try XCTUnwrap(CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down))
        event.type = down ? .keyDown : .keyUp
        event.flags = flags

        return event
    }

    private func modifier(_ code: CGKeyCode, flags: CGEventFlags) throws -> CGEvent {
        let event = try XCTUnwrap(CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: true))
        event.type = .flagsChanged
        event.flags = flags

        return event
    }

    private func describe(_ event: CGEvent) -> String {
        let code = event.getIntegerValueField(.keyboardEventKeycode)

        switch event.type {
        case .keyDown:
            return "down \(code)"
        case .keyUp:
            return "up \(code)"
        case .flagsChanged:
            return "flags \(code) \(event.flags.contains(.maskShift) ? "down" : "up")"
        default:
            return "other"
        }
    }
}

private final class MonitorDelegate: KeyboardMonitorDelegate {
    var isLocked = false
    var chordCount = 0

    func keyboardMonitorDidDetectChord(_ monitor: KeyboardMonitoring) {
        chordCount += 1
        isLocked.toggle()
    }

    func keyboardMonitorShouldBlockInput(_ monitor: KeyboardMonitoring) -> Bool {
        isLocked
    }
}
