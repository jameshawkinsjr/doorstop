import AppKit

/// The door used for the menu bar icon and (via scripts/make_icon.swift) the app icon: open while the Mac is held awake.
enum DoorIcon {
    static func symbolName(active: Bool) -> String { active ? "door.left.hand.open" : "door.left.hand.closed" }

    /// SF Symbol images are templates, so they follow the menu bar's light or dark appearance.
    static func menuBarImage(active: Bool) -> NSImage {
        // Both symbols ship with macOS 12 and later; DoorIconTests checks they exist.
        NSImage(
            systemSymbolName: symbolName(active: active),
            accessibilityDescription: active ? "Doorstop: keeping the Mac awake" : "Doorstop: off"
        )!
    }
}
