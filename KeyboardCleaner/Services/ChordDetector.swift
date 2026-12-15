/// Tracks which keys of a chord are held and reports when the chord is completed.
struct ChordDetector {
    enum Action: Equatable {
        /// The event has nothing to do with a completed chord.
        case pass
        /// The event belongs to a chord press that already fired and should be dropped.
        case swallow
        /// The event completed the chord.
        case toggle
    }

    private let chordKeys: Set<UInt16>
    private var pressedKeys: Set<UInt16> = []
    private var awaitingRelease = false

    init(chord: KeyChord) {
        chordKeys = chord.keyCodes
    }

    mutating func keyDown(_ keyCode: UInt16) -> Action {
        guard chordKeys.contains(keyCode) else { return .pass }

        let wasComplete = isComplete
        pressedKeys.insert(keyCode)

        if isComplete && !wasComplete {
            awaitingRelease = true
            return .toggle
        }

        return awaitingRelease ? .swallow : .pass
    }

    mutating func keyUp(_ keyCode: UInt16) -> Action {
        guard chordKeys.contains(keyCode) else { return .pass }

        pressedKeys.remove(keyCode)
        let action: Action = awaitingRelease ? .swallow : .pass

        if pressedKeys.isEmpty {
            awaitingRelease = false
        }

        return action
    }

    /// Handles a modifier key whose state changed.
    ///
    /// Modifier events don't say whether the key went down or up, and the
    /// modifier's flag stays set while the same modifier on the other side of
    /// the keyboard is held. A change with the flag set therefore counts as a
    /// press only if the key isn't already held.
    mutating func modifierChanged(_ keyCode: UInt16, flagIsSet: Bool) -> Action {
        let isPress = flagIsSet && !pressedKeys.contains(keyCode)

        return isPress ? keyDown(keyCode) : keyUp(keyCode)
    }

    mutating func reset() {
        pressedKeys.removeAll()
        awaitingRelease = false
    }

    private var isComplete: Bool {
        pressedKeys == chordKeys
    }
}
