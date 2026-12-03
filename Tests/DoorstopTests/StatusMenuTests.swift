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

// With the menu bar icon off, sessions still run from the main menu's Session menu and the Dock menu.
// All three come from the same code; this pins that they hold the same session items.
@MainActor @Test func sessionMenusMatchTheStatusMenu() throws {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    func describe(_ menu: NSMenu) -> [String] {
        menu.items.map { item in
            item.isSeparatorItem ? "-" : [item.title, item.keyEquivalent, item.action.map(NSStringFromSelector) ?? "",
                                           item.submenu.map { "\($0.items.count) items" } ?? ""].joined(separator: " | ")
        }
    }
    let status = describe(delegate.buildMenu())
    let main = makeMainMenu(session: delegate.sessionMenu(title: "Session"))
    #expect(main.items.map(\.title) == ["Doorstop", "Edit", "Session", "Window"])
    let session = describe(try #require(main.item(withTitle: "Session")?.submenu))
    let dock = describe(try #require(delegate.applicationDockMenu(app)))

    #expect(session.count == 8)
    #expect(session == Array(status.prefix(session.count)))
    #expect(dock == session)
}
