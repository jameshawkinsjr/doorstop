import AppKit
import Testing
@testable import Doorstop

// A missing symbol would leave the status item without an image, so the app would vanish from the menu bar.
@Test func doorSymbolsExist() {
    for active in [true, false] {
        #expect(NSImage(systemSymbolName: DoorIcon.symbolName(active: active), accessibilityDescription: nil) != nil)
        #expect(DoorIcon.menuBarImage(active: active).isTemplate)
    }
}
