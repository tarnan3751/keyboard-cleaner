# Keyboard Cleaner

A lightweight macOS menu bar app that locks the keyboard so you can clean it without triggering key presses.

## Usage

Hold **Left Shift** and press **~** and **Delete** to lock the keyboard, and do the same again to unlock. You can also lock it from the menu bar icon.

While the keyboard is locked, an overlay covers every screen with a reminder of the shortcut. The trackpad and mouse keep working, so you can also click the overlay's Unlock button.

## Requirements

- macOS 14 or later
- Accessibility permission, requested on first launch

## Building

Open `KeyboardCleaner.xcodeproj` in Xcode 16 or later and run the `KeyboardCleaner` scheme. Select your team under Signing & Capabilities so macOS keeps the Accessibility permission between builds.
