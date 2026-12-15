import AppKit

/// Intercepts keyboard events system-wide with an event tap.
///
/// The tap runs on the main run loop, so the delegate is always called on the
/// main thread.
final class KeyboardMonitor: KeyboardMonitoring {
    /// `NX_SYSDEFINED`, the event type that carries media, volume and brightness keys.
    private static let systemDefinedEventType: UInt32 = 14
    /// `NX_SUBTYPE_AUX_CONTROL_BUTTONS`
    private static let auxControlButtonsSubtype: Int16 = 8

    private static let eventMask: CGEventMask =
        (CGEventMask(1) << CGEventType.keyDown.rawValue)
        | (CGEventMask(1) << CGEventType.keyUp.rawValue)
        | (CGEventMask(1) << CGEventType.flagsChanged.rawValue)
        | (CGEventMask(1) << systemDefinedEventType)

    /// The flag each modifier key sets, by virtual key code.
    private static let modifierFlags: [UInt16: CGEventFlags] = [
        54: .maskCommand,
        55: .maskCommand,
        56: .maskShift,
        60: .maskShift,
        58: .maskAlternate,
        61: .maskAlternate,
        59: .maskControl,
        62: .maskControl,
        63: .maskSecondaryFn
    ]

    weak var delegate: KeyboardMonitorDelegate?

    private var detector: ChordDetector
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    init(chord: KeyChord = .default) {
        detector = ChordDetector(chord: chord)
    }

    deinit {
        stop()
    }

    @discardableResult
    func start() -> Bool {
        guard eventTap == nil else { return true }

        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: Self.eventMask,
            callback: eventTapCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        eventTap = tap
        runLoopSource = source

        return true
    }

    func stop() {
        guard let eventTap else { return }

        CGEvent.tapEnable(tap: eventTap, enable: false)

        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }

        CFMachPortInvalidate(eventTap)

        self.eventTap = nil
        runLoopSource = nil
        detector.reset()
    }

    /// Returns the event to let it through, or `nil` to drop it.
    fileprivate func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // Key releases may have been missed while the tap was off.
            detector.reset()

            if let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
            }

            return Unmanaged.passUnretained(event)
        case .keyDown:
            let code = keyCode(of: event)

            return resolve(detector.keyDown(code), for: event)
        case .keyUp:
            let code = keyCode(of: event)

            return resolve(detector.keyUp(code), for: event)
        case .flagsChanged:
            let code = keyCode(of: event)
            let flagIsSet = Self.modifierFlags[code].map { event.flags.contains($0) } ?? false

            return resolve(detector.modifierChanged(code, flagIsSet: flagIsSet), for: event)
        default:
            let shouldDrop = isBlockingInput && isMediaKey(event, ofType: type)

            return shouldDrop ? nil : Unmanaged.passUnretained(event)
        }
    }

    private var isBlockingInput: Bool {
        delegate?.keyboardMonitorShouldBlockInput(self) ?? false
    }

    private func resolve(_ action: ChordDetector.Action, for event: CGEvent) -> Unmanaged<CGEvent>? {
        if action == .toggle {
            delegate?.keyboardMonitorDidDetectChord(self)

            return nil
        }

        let shouldDrop = action == .swallow || isBlockingInput

        return shouldDrop ? nil : Unmanaged.passUnretained(event)
    }

    private func keyCode(of event: CGEvent) -> UInt16 {
        UInt16(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeycode))
    }

    private func isMediaKey(_ event: CGEvent, ofType type: CGEventType) -> Bool {
        guard type.rawValue == Self.systemDefinedEventType else { return false }

        return NSEvent(cgEvent: event)?.subtype.rawValue == Self.auxControlButtonsSubtype
    }
}

private let eventTapCallback: CGEventTapCallBack = { _, type, event, userInfo in
    guard let userInfo else { return Unmanaged.passUnretained(event) }

    let monitor = Unmanaged<KeyboardMonitor>.fromOpaque(userInfo).takeUnretainedValue()

    return monitor.handle(type: type, event: event)
}
