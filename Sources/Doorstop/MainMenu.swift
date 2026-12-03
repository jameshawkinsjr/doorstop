import AppKit
import DevonshireKit

/// The main menu. macOS shows it only while Doorstop is `.regular`: while the Settings window is open,
/// or always with Show Dock icon on. "Settings…" reaches `AppDelegate.showSettings` through the responder chain.
/// `session` is AppDelegate's Session menu, so sessions work with the menu bar icon off.
@MainActor
func makeMainMenu(session: NSMenu) -> NSMenu {
    let app = NSMenu(title: "Doorstop")
    app.addItem(withTitle: "About Doorstop", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
    app.addItem(.separator())
    app.addItem(withTitle: KitCopyText.labelSettingsMenu, action: #selector(AppDelegate.showSettings), keyEquivalent: ",")
    app.addItem(.separator())
    app.addItem(withTitle: "Hide Doorstop", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
    app.addItem(.separator())
    app.addItem(withTitle: "Quit Doorstop", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

    // For the rule editor's text fields.
    let edit = NSMenu(title: "Edit")
    edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
    edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
    edit.addItem(.separator())
    edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
    edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
    edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
    edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

    let window = NSMenu(title: "Window")
    window.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
    window.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
    window.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
    NSApp.windowsMenu = window

    let main = NSMenu()
    for menu in [app, edit, session, window] {
        main.addItem(withTitle: menu.title, action: nil, keyEquivalent: "").submenu = menu
    }
    return main
}
