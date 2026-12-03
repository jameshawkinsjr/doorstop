import AppKit

// Starts as an accessory (LSUIElement); AppDelegate adds the Dock icon while the window is open or Show Dock icon is on.
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
