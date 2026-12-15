import AppKit

/// What the lock overlay shows: a reminder of the unlock shortcut, and a
/// button for unlocking with the mouse in case the shortcut can't be used.
final class LockOverlayView: NSVisualEffectView {
    /// Called with each key press and release the overlay receives.
    var onKeyEvent: ((NSEvent) -> Void)?
    /// Called when the last of the keys the overlay saw go down has come up.
    var onKeysReleased: (() -> Void)?

    var hasKeysDown: Bool {
        !keysDown.isEmpty
    }

    private let onUnlock: () -> Void
    private var keysDown: Set<UInt16> = []

    init(chord: KeyChord, onUnlock: @escaping () -> Void) {
        self.onUnlock = onUnlock

        super.init(frame: .zero)

        material = .fullScreenUI
        blendingMode = .behindWindow
        state = .active
        appearance = NSAppearance(named: .darkAqua)

        let hint = makeHint(chord: chord)
        let content = NSStackView(views: [makeIcon(), makeTitle(), hint, makeUnlockButton()])
        content.orientation = .vertical
        content.alignment = .centerX
        content.spacing = 14
        content.setCustomSpacing(36, after: hint)
        content.translatesAutoresizingMaskIntoConstraints = false

        addSubview(content)

        NSLayoutConstraint.activate([
            content.centerXAnchor.constraint(equalTo: centerXAnchor),
            content.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Lets the first click on the overlay count, even though the app is never active.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    /// Stray clicks stop here instead of reaching whatever is behind the overlay.
    override func mouseDown(with event: NSEvent) {}

    // Key presses only arrive here when the overlay had to take the keyboard
    // focus from a password field. macOS hides those presses from the event
    // tap, so they are passed on from here instead.

    override var acceptsFirstResponder: Bool {
        true
    }

    override func keyDown(with event: NSEvent) {
        keysDown.insert(event.keyCode)
        onKeyEvent?(event)
    }

    override func keyUp(with event: NSEvent) {
        keysDown.remove(event.keyCode)
        onKeyEvent?(event)

        if keysDown.isEmpty {
            onKeysReleased?()
        }
    }

    private func makeIcon() -> NSImageView {
        let configuration = NSImage.SymbolConfiguration(pointSize: 56, weight: .medium)
        let icon = NSImageView()
        icon.image = NSImage(systemSymbolName: "lock.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration)
        icon.contentTintColor = .labelColor

        return icon
    }

    private func makeTitle() -> NSTextField {
        let title = NSTextField(labelWithString: "Keyboard Locked")
        title.font = .systemFont(ofSize: 36, weight: .semibold)
        title.textColor = .labelColor

        return title
    }

    private func makeHint(chord: KeyChord) -> NSTextField {
        let hint = NSTextField(labelWithString: "Press \(chord.description) to unlock")
        hint.font = .systemFont(ofSize: 18)
        hint.textColor = .secondaryLabelColor

        return hint
    }

    private func makeUnlockButton() -> NSButton {
        let button = NSButton(title: "Unlock", target: self, action: #selector(unlock))
        button.controlSize = .large

        return button
    }

    @objc private func unlock() {
        onUnlock()
    }
}
