import AppKit

/// Owns the menu bar item and keeps it in sync with the lock state.
final class StatusItemController {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

    init() {
        updateIcon(isLocked: false)
    }

    func showPermissionMenu(onGrantAccess: @escaping () -> Void) {
        statusItem.menu = MenuFactory.makePermissionMenu(onGrantAccess: onGrantAccess)
    }

    func showLockMenu(chord: KeyChord, onToggleLock: @escaping () -> Void) {
        statusItem.menu = MenuFactory.makeLockMenu(chord: chord, onToggleLock: onToggleLock)
    }

    func update(isLocked: Bool) {
        updateIcon(isLocked: isLocked)

        let toggleItem = statusItem.menu?.item(withTag: MenuFactory.toggleItemTag)
        toggleItem?.title = MenuFactory.toggleTitle(isLocked: isLocked)
    }

    private func updateIcon(isLocked: Bool) {
        let symbolName = isLocked ? "lock.fill" : "keyboard"
        let description = isLocked ? "Keyboard locked" : "Keyboard unlocked"

        statusItem.button?.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: description)
    }
}
