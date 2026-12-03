import AppKit
import Testing
@testable import Doorstop

// The menu bar icon's menu holds sessions only; every option is in the Settings window. "-" is a separator.
@MainActor @Test func statusMenuHoldsSessionsOnly() {
    let menu = AppDelegate().buildMenu()
    #expect(menu.items.map { $0.isSeparatorItem ? "-" : $0.title } == [
        "",  // the status line, filled in by updateUI()
        "End Session",
        "-",
        "Start New Session", "Indefinitely", "Minutes", "Hours", "Custom Duration…",
        "-",
        "Settings…", "Quit Doorstop",
    ])
    let settings = menu.items.first { $0.title == "Settings…" }
    #expect(settings?.action == #selector(AppDelegate.showSettings))
    #expect(settings?.keyEquivalent == ",")
}
