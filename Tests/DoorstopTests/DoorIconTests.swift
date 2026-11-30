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

// The SF Symbols licence forbids symbols in app icons, so the app icon's door is drawn by hand.
@Test func appIconDoesNotUseSFSymbols() throws {
    let script = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../scripts/make_icon.swift")
    let source = try String(contentsOf: script, encoding: .utf8)
    #expect(!source.contains("systemSymbolName"))
    #expect(!source.contains("DoorIcon"))
}
