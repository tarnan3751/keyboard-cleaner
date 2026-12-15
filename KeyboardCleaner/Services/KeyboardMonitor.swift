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
    /// Marks the events the monitor posts itself, so it never filters them twice.
    private static let ownEventMarker: Int64 = 0x4B43_4C4E

    private static let eventMask: CGEventMask =
        (CGEventMask(1) << CGEventType.keyDown.rawValue)
        | (CGEventMask(1) << CGEventType.keyUp.rawValue)
        | (CGEventMask(1) << CGEventType.flagsChanged.rawValue)
        | (CGEventMask(1) << systemDefinedEventType)

    /// Modifiers that turn a key press into a shortcut, which must not be delayed.
    private static let shortcutFlags: CGEventFlags = [.maskCommand, .maskControl, .maskAlternate]

    weak var delegate: KeyboardMonitorDelegate?

    private let chordKeys: Set<UInt16>
    private let chordModifierFlags: [UInt16: CGEventFlags]
    private var detector: ChordDetector
    /// Key presses kept back while the chord might still be completed.
    private var heldEvents: [CGEvent] = []
    /// Chord keys that apps have seen go down and not yet come up.
    private var keysAppsSawGoDown: Set<UInt16> = []
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var activity: NSObjectProtocol?

    init(chord: KeyChord = .default) {
        chordKeys = chord.keyCodes
        chordModifierFlags = Key.modifierFlags.filter { chord.modifierKeyCodes.contains($0.key) }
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

        // Every keystroke on the Mac waits for this process, so it must not be
        // slowed down by App Nap while it sits in the background.
        activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical],
            reason: "Filtering keyboard input"
        )

        return true
    }

    func stop() {
        guard let eventTap else { return }

        CGEvent.tapEnable(tap: eventTap, enable: false)

        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }

        CFMachPortInvalidate(eventTap)

        if let activity {
            ProcessInfo.processInfo.endActivity(activity)
        }

        self.eventTap = nil
        runLoopSource = nil
        activity = nil
        forgetKeys()
    }

    func receive(_ event: CGEvent) {
        // Modifier changes still come through the tap, even then.
        guard event.type == .keyDown || event.type == .keyUp else { return }

        _ = process(event, type: event.type) { _ in }
    }

    /// Decides what happens to one event from the tap.
    ///
    /// - Parameter post: Sends an extra event to apps ahead of this one.
    /// - Returns: Whether the event carries on to apps.
    func process(_ event: CGEvent, type: CGEventType, post: (CGEvent) -> Void) -> Bool {
        guard event.getIntegerValueField(.eventSourceUserData) != Self.ownEventMarker else { return true }

        switch type {
        case .keyDown, .keyUp, .flagsChanged:
            return processKey(event, type: type, post: post)
        default:
            return !(isBlockingInput && isMediaKey(event, ofType: type))
        }
    }

    fileprivate func handle(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            // Key releases may have been missed while the tap was off.
            forgetKeys()

            if let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
            }

            return Unmanaged.passUnretained(event)
        }

        let carriesOn = process(event, type: type) { $0.tapPostEvent(proxy) }

        return carriesOn ? Unmanaged.passUnretained(event) : nil
    }

    private var isBlockingInput: Bool {
        delegate?.keyboardMonitorShouldBlockInput(self) ?? false
    }

    private func processKey(_ event: CGEvent, type: CGEventType, post: (CGEvent) -> Void) -> Bool {
        let code = keyCode(of: event)
        let isLocked = isBlockingInput
        var chordFellApart = false
        let action: ChordDetector.Action

        if type == .flagsChanged {
            let flagIsSet = Key.modifierFlags[code].map { event.flags.contains($0) } ?? false
            action = detector.modifierChanged(code, flagIsSet: flagIsSet)
        } else {
            chordFellApart = noticeMissedModifierReleases(in: event.flags)
            action = type == .keyDown
                ? detector.keyDown(code, canHold: event.flags.isDisjoint(with: Self.shortcutFlags))
                : detector.keyUp(code)
        }

        if action == .toggle {
            heldEvents.removeAll()

            if !isLocked {
                releaseKeysAppsSawGoDown(flags: event.flags, post: post)
            }

            keysAppsSawGoDown.removeAll()
            delegate?.keyboardMonitorDidDetectChord(self)

            return false
        }

        if chordFellApart || action == .releaseHeld {
            if !isLocked {
                heldEvents.forEach { replay($0, post: post) }
            }

            heldEvents.removeAll()
        }

        if isLocked || action == .swallow {
            return false
        }

        if action == .hold, let copy = event.copy() {
            heldEvents.append(copy)

            return false
        }

        noteDelivery(of: code, type: type)

        return true
    }

    /// A key event without a modifier's flag proves that modifier is up, even
    /// if its release was never seen, as happens while a password field has
    /// the keyboard to itself.
    ///
    /// - Returns: Whether that left held events to send on.
    private func noticeMissedModifierReleases(in flags: CGEventFlags) -> Bool {
        var chordFellApart = false

        for (code, flag) in chordModifierFlags where !flags.contains(flag) && detector.isPressed(code) {
            if detector.modifierChanged(code, flagIsSet: false) == .releaseHeld {
                chordFellApart = true
            }

            keysAppsSawGoDown.remove(code)
        }

        return chordFellApart
    }

    private func replay(_ event: CGEvent, post: (CGEvent) -> Void) {
        keysAppsSawGoDown.insert(keyCode(of: event))
        markAsOwn(event)
        post(event)
    }

    private func noteDelivery(of code: UInt16, type: CGEventType) {
        guard chordKeys.contains(code) else { return }

        let wentDown = type == .keyDown || (type == .flagsChanged && detector.isPressed(code))

        if wentDown {
            keysAppsSawGoDown.insert(code)
        } else {
            keysAppsSawGoDown.remove(code)
        }
    }

    /// Once the keyboard is locked, apps never see the chord's keys come back
    /// up. An app that tracks key state itself, such as a virtual machine,
    /// would treat them as stuck, so they are released here on its behalf.
    private func releaseKeysAppsSawGoDown(flags: CGEventFlags, post: (CGEvent) -> Void) {
        var flags = flags
        // Typing keys come up before the modifiers they were pressed with.
        let codes = keysAppsSawGoDown.sorted { Key.modifierFlags[$0] == nil && Key.modifierFlags[$1] != nil }

        for code in codes {
            guard let release = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: false) else { continue }

            if let flag = Key.modifierFlags[code] {
                flags.remove(flag)
                release.type = .flagsChanged
            }

            release.flags = flags
            markAsOwn(release)
            post(release)
        }
    }

    private func markAsOwn(_ event: CGEvent) {
        event.setIntegerValueField(.eventSourceUserData, value: Self.ownEventMarker)
    }

    private func forgetKeys() {
        detector.reset()
        heldEvents.removeAll()
        keysAppsSawGoDown.removeAll()
    }

    private func keyCode(of event: CGEvent) -> UInt16 {
        UInt16(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeycode))
    }

    private func isMediaKey(_ event: CGEvent, ofType type: CGEventType) -> Bool {
        guard type.rawValue == Self.systemDefinedEventType else { return false }

        return NSEvent(cgEvent: event)?.subtype.rawValue == Self.auxControlButtonsSubtype
    }
}

private let eventTapCallback: CGEventTapCallBack = { proxy, type, event, userInfo in
    guard let userInfo else { return Unmanaged.passUnretained(event) }

    let monitor = Unmanaged<KeyboardMonitor>.fromOpaque(userInfo).takeUnretainedValue()

    return monitor.handle(proxy: proxy, type: type, event: event)
}
