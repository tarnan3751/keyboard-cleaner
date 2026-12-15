/// Tracks which keys of a chord are down and reports when the chord is completed.
///
/// The chord's own keys would otherwise type into the app in front on the way
/// to completing it. So once the chord's modifiers are down, presses of its
/// other keys are held back until the chord either completes, and they are
/// dropped, or falls apart, and they are sent on as if nothing had happened.
struct ChordDetector {
    enum Action: Equatable {
        /// Let the event through.
        case pass
        /// Drop the event: it belongs to a chord press that already fired.
        case swallow
        /// Keep the event back: it may turn out to be part of the chord.
        case hold
        /// The chord fell apart: send on the held events, then let this one through.
        case releaseHeld
        /// The event completed the chord: drop it along with the held events.
        case toggle
    }

    private let chordKeys: Set<UInt16>
    private let modifierKeys: Set<UInt16>
    private var pressedKeys: Set<UInt16> = []
    private var heldKeys: Set<UInt16> = []
    private var awaitingRelease = false

    init(chord: KeyChord) {
        chordKeys = chord.keyCodes
        modifierKeys = chord.modifierKeyCodes
    }

    func isPressed(_ keyCode: UInt16) -> Bool {
        pressedKeys.contains(keyCode)
    }

    /// - Parameter canHold: Pass `false` when the press must not be delayed,
    ///   for example because another modifier turns it into a different shortcut.
    mutating func keyDown(_ keyCode: UInt16, canHold: Bool = true) -> Action {
        guard chordKeys.contains(keyCode) else { return releaseHeldKeys() }

        if pressedKeys.contains(keyCode) {
            return keyRepeated(keyCode)
        }

        pressedKeys.insert(keyCode)

        if pressedKeys == chordKeys {
            heldKeys.removeAll()
            awaitingRelease = true

            return .toggle
        }

        if awaitingRelease {
            return .swallow
        }

        if canHold, !modifierKeys.contains(keyCode), modifierKeys.isSubset(of: pressedKeys) {
            heldKeys.insert(keyCode)

            return .hold
        }

        return releaseHeldKeys()
    }

    mutating func keyUp(_ keyCode: UInt16) -> Action {
        guard chordKeys.contains(keyCode) else { return .pass }

        pressedKeys.remove(keyCode)

        if awaitingRelease {
            if pressedKeys.isEmpty {
                awaitingRelease = false
            }

            return .swallow
        }

        return releaseHeldKeys()
    }

    /// Handles a modifier key whose state changed.
    ///
    /// Modifier events don't say whether the key went down or up, and the
    /// modifier's flag stays set while the same modifier on the other side of
    /// the keyboard is held. A change with the flag set therefore counts as a
    /// press only if the key isn't already down.
    mutating func modifierChanged(_ keyCode: UInt16, flagIsSet: Bool) -> Action {
        // Any other modifier changes what a held key would mean.
        guard chordKeys.contains(keyCode) else { return releaseHeldKeys() }

        let isPress = flagIsSet && !pressedKeys.contains(keyCode)

        return isPress ? keyDown(keyCode) : keyUp(keyCode)
    }

    mutating func reset() {
        pressedKeys.removeAll()
        heldKeys.removeAll()
        awaitingRelease = false
    }

    private mutating func keyRepeated(_ keyCode: UInt16) -> Action {
        if awaitingRelease {
            return .swallow
        }

        // A key held long enough to repeat is being typed, not used for the chord.
        return heldKeys.contains(keyCode) ? releaseHeldKeys() : .pass
    }

    private mutating func releaseHeldKeys() -> Action {
        guard !heldKeys.isEmpty else { return .pass }

        heldKeys.removeAll()

        return .releaseHeld
    }
}
