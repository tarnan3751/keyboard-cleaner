/// Watches the keyboard and reports to its delegate.
protocol KeyboardMonitoring: AnyObject {
    var delegate: KeyboardMonitorDelegate? { get set }

    /// Starts watching the keyboard. Returns `false` if that isn't possible.
    @discardableResult
    func start() -> Bool

    func stop()
}
