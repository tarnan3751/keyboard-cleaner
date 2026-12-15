protocol KeyboardMonitorDelegate: AnyObject {
    /// Called when the toggle chord is pressed.
    func keyboardMonitorDidDetectChord(_ monitor: KeyboardMonitoring)

    /// Whether keyboard input should currently be dropped.
    func keyboardMonitorShouldBlockInput(_ monitor: KeyboardMonitoring) -> Bool
}
