import AppKit

enum MenuFactory {
    static let toggleItemTag = 1

    /// The menu shown until Accessibility access has been granted.
    static func makePermissionMenu(onGrantAccess: @escaping () -> Void) -> NSMenu {
        let menu = NSMenu()
        menu.addItem(makeItem(title: "Grant Accessibility Access…", handler: onGrantAccess))
        menu.addItem(.separator())
        menu.addItem(makeQuitItem())

        return menu
    }

    static func makeLockMenu(chord: KeyChord, onToggleLock: @escaping () -> Void) -> NSMenu {
        let toggleItem = makeItem(title: toggleTitle(isLocked: false), handler: onToggleLock)
        toggleItem.tag = toggleItemTag

        let menu = NSMenu()
        menu.addItem(toggleItem)
        menu.addItem(NSMenuItem(title: "Shortcut: \(chord.description)", action: nil, keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(makeQuitItem())

        return menu
    }

    static func toggleTitle(isLocked: Bool) -> String {
        isLocked ? "Unlock Keyboard" : "Lock Keyboard"
    }

    private static func makeItem(title: String, handler: @escaping () -> Void) -> NSMenuItem {
        let action = MenuAction(handler: handler)
        let item = NSMenuItem(title: title, action: #selector(MenuAction.runHandler), keyEquivalent: "")
        item.target = action
        // A menu item doesn't retain its target, so the item keeps the action alive.
        item.representedObject = action

        return item
    }

    private static func makeQuitItem() -> NSMenuItem {
        NSMenuItem(
            title: "Quit Keyboard Cleaner",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
    }
}

/// Lets a menu item run a closure.
private final class MenuAction: NSObject {
    private let handler: () -> Void

    init(handler: @escaping () -> Void) {
        self.handler = handler
    }

    @objc func runHandler() {
        handler()
    }
}
