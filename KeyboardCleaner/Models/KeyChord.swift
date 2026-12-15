/// A physical key, identified by its virtual key code.
struct Key: Hashable {
    let code: UInt16
    let name: String

    static let grave = Key(code: 50, name: "~")
    static let delete = Key(code: 51, name: "Delete")
    static let leftShift = Key(code: 56, name: "Left Shift")
}

/// A set of keys that toggles the keyboard lock when held together.
struct KeyChord: Equatable {
    let keys: [Key]

    static let `default` = KeyChord(keys: [.grave, .leftShift, .delete])

    var keyCodes: Set<UInt16> {
        Set(keys.map(\.code))
    }

    var description: String {
        keys.map(\.name).joined(separator: " + ")
    }
}
