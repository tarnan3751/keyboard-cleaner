import CoreGraphics

/// A physical key, identified by its virtual key code.
struct Key: Hashable {
    let code: UInt16
    let name: String
    /// Modifier keys report presses as flag changes and type nothing themselves.
    var isModifier = false

    static let grave = Key(code: 50, name: "~")
    static let delete = Key(code: 51, name: "Delete")
    static let leftShift = Key(code: 56, name: "Left Shift", isModifier: true)

    /// The flag each modifier key sets while it is down, by virtual key code.
    static let modifierFlags: [UInt16: CGEventFlags] = [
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
}

/// A set of keys that toggles the keyboard lock when held together.
struct KeyChord: Equatable {
    let keys: [Key]

    static let `default` = KeyChord(keys: [.leftShift, .grave, .delete])

    var keyCodes: Set<UInt16> {
        Set(keys.map(\.code))
    }

    var modifierKeyCodes: Set<UInt16> {
        Set(keys.filter(\.isModifier).map(\.code))
    }

    var description: String {
        keys.map(\.name).joined(separator: " + ")
    }
}
