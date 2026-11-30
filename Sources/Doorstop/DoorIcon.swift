import AppKit

/// The menu bar icon: a door, open while the Mac is held awake. (The app icon is drawn by hand in scripts/make_icon.swift.)
enum DoorIcon {
    static func symbolName(active: Bool) -> String { active ? "door.left.hand.open" : "door.left.hand.closed" }

    /// SF Symbol images are templates, so they follow the menu bar's light or dark appearance.
    static func menuBarImage(active: Bool) -> NSImage {
        // Both symbols ship with macOS 13 (SF Symbols 4) and later; DoorIconTests checks they exist.
        NSImage(
            systemSymbolName: symbolName(active: active),
            accessibilityDescription: active ? "Doorstop: keeping the Mac awake" : "Doorstop: off"
        )!
    }
}
