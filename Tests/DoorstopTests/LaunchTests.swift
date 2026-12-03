import Testing
@testable import Doorstop

// Of the eight launches, only one by hand with neither icon on opens the window. Login launches stay quiet,
// and with either icon on Doorstop is already visible.
@Test func launchOpensTheWindowOnlyWhenNothingElseShows() {
    var opening: [String] = []
    for dock in [false, true] {
        for menuBar in [false, true] {
            for atLogin in [false, true]
            where AppDelegate.opensWindowAtLaunch(showDockIcon: dock, showMenuBarIcon: menuBar, launchedAtLogin: atLogin) {
                opening.append("dock \(dock), menu bar \(menuBar), at login \(atLogin)")
            }
        }
    }
    #expect(opening == ["dock false, menu bar false, at login false"])
}
