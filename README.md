# Keyboard Cleaner

A lightweight macOS menu bar app that locks the keyboard so you can clean it without triggering key presses.

## Usage

Press **~ + Left Shift + Delete** to lock the keyboard, and press it again to unlock. You can also toggle the lock from the menu bar icon, since the trackpad and mouse keep working while the keyboard is locked.

## Requirements

- macOS 14 or later
- Accessibility permission, requested on first launch

## Building

Open `KeyboardCleaner.xcodeproj` in Xcode 16 or later and run the `KeyboardCleaner` scheme. Select your team under Signing & Capabilities so macOS keeps the Accessibility permission between builds.
