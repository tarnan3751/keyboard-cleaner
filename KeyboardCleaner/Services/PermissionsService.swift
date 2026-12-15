import AppKit
import ApplicationServices

/// Checks, requests and watches the Accessibility permission the event tap depends on.
final class PermissionsService {
    private static let accessibilitySettingsURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
    )

    /// Posted system-wide when an app's Accessibility access changes.
    private static let accessChangedNotification = Notification.Name("com.apple.accessibility.api")

    private var onAccessChange: ((Bool) -> Void)?
    private var lastKnownAccess = false
    private var pollTimer: Timer?
    private var notificationObserver: NSObjectProtocol?

    deinit {
        pollTimer?.invalidate()

        if let notificationObserver {
            DistributedNotificationCenter.default().removeObserver(notificationObserver)
        }
    }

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

    /// Calls `onChange` each time access is granted or taken away.
    func observeAccessibilityAccess(onChange: @escaping (Bool) -> Void) {
        onAccessChange = onChange
        lastKnownAccess = hasAccessibilityAccess

        // The notification gets a change noticed at once. The timer is the
        // fallback, because the notification is not a documented one.
        if notificationObserver == nil {
            notificationObserver = DistributedNotificationCenter.default().addObserver(
                forName: Self.accessChangedNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.checkAccess()
            }
        }

        pollTimer?.invalidate()

        let timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.checkAccess()
        }
        timer.tolerance = 0.25
        pollTimer = timer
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

    private func checkAccess() {
        let hasAccess = hasAccessibilityAccess

        guard hasAccess != lastKnownAccess else { return }

        lastKnownAccess = hasAccess
        onAccessChange?(hasAccess)
    }
}
