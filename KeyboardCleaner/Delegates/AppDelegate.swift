import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let permissions = PermissionsService()

    private var statusItemController: StatusItemController?
    private var overlayController: LockOverlayController?
    private var viewModel: LockViewModel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !isRunningTests else { return }

        statusItemController = StatusItemController()

        if permissions.hasAccessibilityAccess {
            activate()
        } else {
            requestAccessibilityAccess()
        }
    }

    private var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    private func activate() {
        let chord = KeyChord.default
        let viewModel = LockViewModel(monitor: KeyboardMonitor(chord: chord))

        guard viewModel.start() else {
            showStartFailureAlert()
            return
        }

        // The shortcut is detected inside the event tap callback, which has to
        // return quickly, so the interface catches up on the next run loop pass.
        viewModel.onStateChange = { [weak self] isLocked in
            DispatchQueue.main.async {
                self?.statusItemController?.update(isLocked: isLocked)
                self?.overlayController?.update(isLocked: isLocked)
            }
        }

        statusItemController?.showLockMenu(chord: chord) { [weak viewModel] in
            viewModel?.toggleLock()
        }

        overlayController = LockOverlayController(chord: chord) { [weak viewModel] in
            guard let viewModel, viewModel.isLocked else { return }

            viewModel.toggleLock()
        }

        self.viewModel = viewModel
    }

    private func requestAccessibilityAccess() {
        statusItemController?.showPermissionMenu { [weak self] in
            self?.permissions.openAccessibilitySettings()
        }

        permissions.requestAccessibilityAccess()

        // The event tap is only reliable in a process that launched with access.
        permissions.waitForAccessibilityAccess { [weak self] in
            self?.permissions.relaunch()
        }
    }

    private func showStartFailureAlert() {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Keyboard Cleaner couldn't start"
        alert.informativeText = """
            macOS didn't let it watch the keyboard. In System Settings, remove Keyboard Cleaner \
            from Privacy & Security > Accessibility, add it again, then reopen the app.
            """
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Quit")

        NSApp.activate()

        if alert.runModal() == .alertFirstButtonReturn {
            permissions.openAccessibilitySettings()
        }

        NSApp.terminate(nil)
    }
}
