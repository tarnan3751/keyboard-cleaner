import AppKit
import Carbon.HIToolbox

/// Covers every screen with the lock overlay while the keyboard is locked.
final class LockOverlayController {
    private(set) var panels: [NSPanel] = []

    private let chord: KeyChord
    private let onUnlock: () -> Void
    private let onKeyEvent: (NSEvent) -> Void
    private var screenObserver: NSObjectProtocol?
    private var isWaitingToHide = false

    /// The longest the overlay stays up after unlocking, waiting for keys to come up.
    private static let longestWaitToHide: TimeInterval = 2

    /// - Parameter onKeyEvent: Called with the key presses the overlay
    ///   receives while it has the keyboard focus.
    init(chord: KeyChord, onUnlock: @escaping () -> Void, onKeyEvent: @escaping (NSEvent) -> Void = { _ in }) {
        self.chord = chord
        self.onUnlock = onUnlock
        self.onKeyEvent = onKeyEvent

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
        showPanels()
        takeFocusFromSecureInput()
    }

    private func hide() {
        // Closing the overlay hands the keyboard back to the password field.
        // Keys that are still down would then repeat into it, so the overlay
        // stays until they have come up.
        guard let overlay = overlayWithKeyboardFocus, overlay.hasKeysDown else {
            removePanels()
            return
        }

        isWaitingToHide = true
        overlay.onKeysReleased = { [weak self] in
            // Not while the overlay is still handling the event.
            DispatchQueue.main.async {
                self?.finishHiding()
            }
        }

        // An unlocked keyboard must never be left behind the overlay.
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.longestWaitToHide) { [weak self] in
            self?.finishHiding()
        }
    }

    private func finishHiding() {
        if isWaitingToHide {
            removePanels()
        }
    }

    private var overlayWithKeyboardFocus: LockOverlayView? {
        let panel = panels.first { ($0 as? OverlayPanel)?.canTakeFocus == true }

        return panel?.contentView as? LockOverlayView
    }

    private func showPanels() {
        removePanels()

        panels = NSScreen.screens.map { makePanel(for: $0) }
        panels.forEach { $0.orderFrontRegardless() }
    }

    private func removePanels() {
        isWaitingToHide = false
        panels.forEach { $0.orderOut(nil) }
        panels.removeAll()
    }

    /// Displays may be connected, removed or resized while the overlay is up.
    private func screensDidChange() {
        if !panels.isEmpty {
            showPanels()
        }
    }

    /// While a password field has the keyboard, macOS hides key presses from
    /// every event tap, so they can't be blocked there. The overlay takes the
    /// keyboard focus instead, so that the presses come to it and not to the
    /// password field. The focus goes back when the overlay closes.
    private func takeFocusFromSecureInput() {
        guard IsSecureEventInputEnabled(), let panel = panels.first as? OverlayPanel else { return }

        panel.canTakeFocus = true
        panel.makeKey()
        panel.makeFirstResponder(panel.contentView)
    }

    private func makePanel(for screen: NSScreen) -> NSPanel {
        // A non-activating panel keeps the app the user was in active, so they
        // are back where they left off as soon as the keyboard is unlocked.
        let panel = OverlayPanel(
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

        let overlay = LockOverlayView(chord: chord, onUnlock: onUnlock)
        overlay.onKeyEvent = onKeyEvent
        panel.contentView = overlay
        panel.setFrame(screen.frame, display: true)

        return panel
    }
}

/// A panel that only takes the keyboard focus once it has been told it may.
private final class OverlayPanel: NSPanel {
    var canTakeFocus = false

    override var canBecomeKey: Bool {
        canTakeFocus
    }
}
