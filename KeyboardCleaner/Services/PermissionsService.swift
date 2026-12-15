import AppKit
import ApplicationServices

/// Checks and requests the Accessibility permission the event tap depends on.
final class PermissionsService {
    private static let accessibilitySettingsURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
    )

    private var pollTimer: Timer?

    var hasAccessibilityAccess: Bool {
        AXIsProcessTrusted()
    }

    /// Shows the system prompt, which also adds the app to the Accessibility list.
    func requestAccessibilityAccess() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary

        _ = AXIsProcessTrustedWithOptions(options)
    }

    func openAccessibilitySettings() {
        guard let url = Self.accessibilitySettingsURL else { return }

        NSWorkspace.shared.open(url)
    }

    /// Calls `onGranted` once, as soon as access has been granted.
    func waitForAccessibilityAccess(onGranted: @escaping () -> Void) {
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
            guard let self, self.hasAccessibilityAccess else { return }

            timer.invalidate()
            self.pollTimer = nil
            onGranted()
        }
    }

    /// Opens a fresh instance of the app and quits this one.
    func relaunch() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true

        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, _ in
            DispatchQueue.main.async {
                NSApp.terminate(nil)
            }
        }
    }
}
