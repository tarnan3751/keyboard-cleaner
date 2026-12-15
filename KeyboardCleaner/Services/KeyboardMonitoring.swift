import CoreGraphics

/// Watches the keyboard and reports to its delegate.
protocol KeyboardMonitoring: AnyObject {
    var delegate: KeyboardMonitorDelegate? { get set }

    /// Starts watching the keyboard. Returns `false` if that isn't possible.
    @discardableResult
    func start() -> Bool

    func stop()

    /// Takes a key press or release that reached the app directly. macOS
    /// keeps those away from the event tap while a password field is in use.
    func receive(_ event: CGEvent)
}
