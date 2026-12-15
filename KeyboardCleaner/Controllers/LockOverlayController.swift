import AppKit

/// Covers every screen with the lock overlay while the keyboard is locked.
final class LockOverlayController {
    private(set) var panels: [NSPanel] = []

    private let chord: KeyChord
    private let onUnlock: () -> Void
    private var screenObserver: NSObjectProtocol?

    init(chord: KeyChord, onUnlock: @escaping () -> Void) {
        self.chord = chord
        self.onUnlock = onUnlock

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.screensDidChange()
        }
    }

    deinit {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
    }

    func update(isLocked: Bool) {
        if isLocked {
            show()
        } else {
            hide()
        }
    }

    private func show() {
        hide()

        panels = NSScreen.screens.map { makePanel(for: $0) }
        panels.forEach { $0.orderFrontRegardless() }
    }

    private func hide() {
        panels.forEach { $0.orderOut(nil) }
        panels.removeAll()
    }

    /// Displays may be connected, removed or resized while the overlay is up.
    private func screensDidChange() {
        if !panels.isEmpty {
            show()
        }
    }

    private func makePanel(for screen: NSScreen) -> NSPanel {
        // A non-activating panel keeps the app the user was in active, so they
        // are back where they left off as soon as the keyboard is unlocked.
        let panel = NSPanel(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.contentView = LockOverlayView(chord: chord, onUnlock: onUnlock)
        panel.setFrame(screen.frame, display: true)

        return panel
    }
}
