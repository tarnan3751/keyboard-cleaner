/// Holds the lock state and decides whether keyboard input gets through.
final class LockViewModel {
    private(set) var isLocked = false

    var onStateChange: ((Bool) -> Void)?

    private let monitor: KeyboardMonitoring

    init(monitor: KeyboardMonitoring) {
        self.monitor = monitor
        monitor.delegate = self
    }

    /// Starts watching the keyboard. Returns `false` if that isn't possible.
    func start() -> Bool {
        monitor.start()
    }

    /// Stops watching the keyboard, which also unlocks it.
    func stop() {
        monitor.stop()

        if isLocked {
            toggleLock()
        }
    }

    func toggleLock() {
        isLocked.toggle()
        onStateChange?(isLocked)
    }
}

extension LockViewModel: KeyboardMonitorDelegate {
    func keyboardMonitorDidDetectChord(_ monitor: KeyboardMonitoring) {
        toggleLock()
    }

    func keyboardMonitorShouldBlockInput(_ monitor: KeyboardMonitoring) -> Bool {
        isLocked
    }
}
