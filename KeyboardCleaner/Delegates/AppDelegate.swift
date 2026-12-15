import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let permissions = PermissionsService()

    private var statusItemController: StatusItemController?
    private var overlayController: LockOverlayController?
    private var viewModel: LockViewModel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !isRunningTests else { return }

        quitOtherInstances()

        statusItemController = StatusItemController()

        if permissions.hasAccessibilityAccess {
            activate()
        } else {
            showPermissionMenu()
            permissions.requestAccessibilityAccess()
        }

        permissions.observeAccessibilityAccess { [weak self] hasAccess in
            self?.accessibilityAccessDidChange(hasAccess)
        }
    }

    private var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    /// Two copies would both grab the keyboard and fall out of step with each
    /// other, so the one opened last takes over.
    private func quitOtherInstances() {
        guard let bundleIdentifier = Bundle.main.bundleIdentifier else { return }

        let ownProcess = ProcessInfo.processInfo.processIdentifier

        NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier)
            .filter { $0.processIdentifier != ownProcess }
            .forEach { $0.terminate() }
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

        overlayController = LockOverlayController(
            chord: chord,
            onUnlock: { [weak viewModel] in
                guard let viewModel, viewModel.isLocked else { return }

                viewModel.toggleLock()
            },
            onKeyEvent: { [weak viewModel] event in
                guard let keyEvent = event.cgEvent else { return }

                viewModel?.keyEventReachedApp(keyEvent)
            }
        )

        self.viewModel = viewModel
    }

    /// Lets go of the keyboard. macOS can stop delivering input to the whole
    /// Mac while an app it no longer trusts still has a live event tap, so
    /// this has to happen as soon as access is taken away.
    private func deactivate() {
        viewModel?.stop()
        viewModel = nil

        overlayController?.update(isLocked: false)
        overlayController = nil

        statusItemController?.update(isLocked: false)
        showPermissionMenu()
    }

    private func accessibilityAccessDidChange(_ hasAccess: Bool) {
        if hasAccess {
            // The event tap is only reliable in a process that launched with access.
            permissions.relaunch()
        } else {
            deactivate()
        }
    }

    private func showPermissionMenu() {
        statusItemController?.showPermissionMenu { [weak self] in
            self?.permissions.openAccessibilitySettings()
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
