import AppKit
import Combine
import CoreLocation
import DevonshireKit
import IOKit.ps
import notify

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    enum DefaultsKey {
        static let keepDisplayAwake = "keepDisplayAwake"
        static let showCountdown = "showCountdown"
        static let completionSound = "completionSound"
        static let awakeRules = "awakeRules"
        // Replaced by awakeRules; read once to migrate.
        static let keepAwakeOnBattery = "keepAwakeOnBattery"
        static let keepAwakeOnWiFi = "keepAwakeOnWiFi"
        static let keepAwakeSSID = "keepAwakeSSID"
    }

    /// Preset durations offered in the menu, in minutes.
    private static let presets: [Int] = [5, 10, 15, 30, 60, 120, 180, 240, 360, 480]

    private let assertion = SleepAssertion()
    private let updater = Updater()
    private let presence = AppPresence(dockIconDefault: false, hasMenuBarIcon: true)
    private let defaults = UserDefaults.standard
    private let activeIcon = DoorIcon.menuBarImage(active: true)
    private let inactiveIcon = DoorIcon.menuBarImage(active: false)

    private var statusItem: NSStatusItem!
    /// "Session inactive", "Active — 04:59 left …": the first item of every session menu.
    private var statusLine = ""
    /// The menu bar icon's menu and the main menu's Session menu, which `updateUI()` keeps current while open.
    private var liveSessionMenus: [NSMenu] = []
    private var menuBarIconSwitch: AnyCancellable?
    /// Held so a playing sound isn't deallocated mid-playback.
    private var currentSound: NSSound?

    private var isActive = false
    /// nil while active means the session runs indefinitely.
    private var endDate: Date?
    private var ticker: Timer?

    /// Name of the rule holding the Mac awake outside a session; nil when no rule applies.
    private var autoHoldReason: String?
    private var powerSourceToken: Int32 = 0
    /// Created on first use, so the Location prompt only appears when a Wi-Fi rule is set up.
    private var locationManager: CLLocationManager?
    /// Waiting for the Location answer to read the network name for the rule editor.
    private var pendingNetworkHandler: ((String) -> Void)?
    private var settingsWindow: SettingsWindowController?

    // The Sessions settings; the Settings window stores them.
    private var keepDisplayAwake: Bool { defaults.bool(forKey: DefaultsKey.keepDisplayAwake) }
    private var showCountdown: Bool { defaults.bool(forKey: DefaultsKey.showCountdown) }

    /// Keep-awake rules, stored as JSON.
    private var rules: [AwakeRule] {
        get { defaults.data(forKey: DefaultsKey.awakeRules).flatMap { try? JSONDecoder().decode([AwakeRule].self, from: $0) } ?? [] }
        set { defaults.set(try? JSONEncoder().encode(newValue), forKey: DefaultsKey.awakeRules) }
    }

    /// Name of the system sound played when a timed session finishes; empty means no sound.
    private var completionSound: String { defaults.string(forKey: DefaultsKey.completionSound) ?? "" }

    /// Sound names from /System/Library/Sounds, e.g. "Glass", "Ping".
    static let systemSounds: [String] = {
        let directory = URL(fileURLWithPath: "/System/Library/Sounds")
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return files.map { $0.deletingPathExtension().lastPathComponent }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }()

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        defaults.register(defaults: [
            DefaultsKey.keepDisplayAwake: true,
            DefaultsKey.showCountdown: true,
            DefaultsKey.completionSound: "Glass",
        ])
        migrateRules()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.imagePosition = .imageLeading
        let statusMenu = buildMenu()
        statusItem.menu = statusMenu
        statusItem.isVisible = presence.showMenuBarIcon
        // objectWillChange comes before the change, so the switch is read once it has happened.
        menuBarIconSwitch = presence.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] _ in
            guard let self else { return }
            statusItem.isVisible = presence.showMenuBarIcon
        }
        let session = sessionMenu(title: "Session")
        NSApp.mainMenu = makeMainMenu(session: session)
        liveSessionMenus = [statusMenu, session]
        presence.windowClosed()  // the Dock icon, from Show Dock icon

        notify_register_dispatch(kIOPSNotifyPowerSource, &powerSourceToken, .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.reevaluateRules() }
        }
        // shortcut: polls the SSID every 30 s instead of CoreWLAN events; switch to CWEventDelegate if 30 s lag matters.
        let poll = Timer(timeInterval: 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.reevaluateRules() }
        }
        poll.tolerance = 5
        RunLoop.main.add(poll, forMode: .common)
        reevaluateRules()

        updater.canInstall = { [weak self] in self?.isActive != true }
        updater.start()

        let launch = NSAppleEventManager.shared().currentAppleEvent
        let atLogin = launch?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
        if Self.opensWindowAtLaunch(showDockIcon: presence.showDockIcon, showMenuBarIcon: presence.showMenuBarIcon, launchedAtLogin: atLogin) {
            showSettings()
        }
    }

    /// With neither icon showing, a launch by hand would look like nothing happened, so it opens the window.
    /// A login launch stays quiet; opening Doorstop again still shows the window.
    nonisolated static func opensWindowAtLaunch(showDockIcon: Bool, showMenuBarIcon: Bool, launchedAtLogin: Bool) -> Bool {
        !showDockIcon && !showMenuBarIcon && !launchedAtLogin
    }

    /// The session items, so sessions work from the Dock with the menu bar icon off.
    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        sessionMenu()
    }

    /// Opening Doorstop again (Finder, Spotlight, the Dock) shows the window, so it's never out of reach.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showSettings() }
        return false
    }

    /// Turns the old battery / Wi-Fi settings into rules, once: afterwards the rules key exists.
    private func migrateRules() {
        guard defaults.object(forKey: DefaultsKey.awakeRules) == nil else { return }
        rules = AwakeRules.migrated(
            keepAwakeOnBattery: defaults.bool(forKey: DefaultsKey.keepAwakeOnBattery),
            keepAwakeOnWiFi: defaults.bool(forKey: DefaultsKey.keepAwakeOnWiFi),
            ssid: defaults.string(forKey: DefaultsKey.keepAwakeSSID) ?? "",
            keepDisplayAwake: keepDisplayAwake
        )
        for key in [DefaultsKey.keepAwakeOnBattery, DefaultsKey.keepAwakeOnWiFi, DefaultsKey.keepAwakeSSID] {
            defaults.removeObject(forKey: key)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        assertion.release()
    }

    // MARK: - Menu

    /// The menu bar icon's menu: the session items, then Settings… and Quit.
    func buildMenu() -> NSMenu {
        let menu = sessionMenu()
        menu.addItem(.separator())
        let settings = NSMenuItem(title: KitCopyText.labelSettingsMenu, action: #selector(showSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        let quit = NSMenuItem(title: "Quit Doorstop", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)
        return menu
    }

    /// The status line, End Session and Start New Session. The menu bar icon's menu, the main menu's Session
    /// menu and the Dock menu are all made here, so they can't drift.
    func sessionMenu(title: String = "") -> NSMenu {
        let menu = NSMenu(title: title)
        menu.delegate = self
        menu.autoenablesItems = false

        let status = NSMenuItem(title: statusLine, action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)

        let end = NSMenuItem(title: "End Session", action: #selector(endSessionClicked), keyEquivalent: "e")
        end.target = self
        end.isEnabled = isActive
        menu.addItem(end)

        menu.addItem(.separator())
        menu.addItem(sectionHeader("Start New Session"))

        let indefinite = NSMenuItem(title: "Indefinitely", action: #selector(startIndefinitely), keyEquivalent: "i")
        indefinite.target = self
        menu.addItem(indefinite)

        let minutesMenu = NSMenu()
        let hoursMenu = NSMenu()
        for minutes in Self.presets {
            let item = NSMenuItem(title: Self.describe(minutes: minutes), action: #selector(startPreset(_:)), keyEquivalent: "")
            item.target = self
            item.tag = minutes
            (minutes < 60 ? minutesMenu : hoursMenu).addItem(item)
        }
        let minutesItem = NSMenuItem(title: "Minutes", action: nil, keyEquivalent: "")
        minutesItem.submenu = minutesMenu
        menu.addItem(minutesItem)
        let hoursItem = NSMenuItem(title: "Hours", action: nil, keyEquivalent: "")
        hoursItem.submenu = hoursMenu
        menu.addItem(hoursItem)

        let custom = NSMenuItem(title: "Custom Duration…", action: #selector(startCustom), keyEquivalent: "d")
        custom.target = self
        menu.addItem(custom)
        return menu
    }

    private func sectionHeader(_ title: String) -> NSMenuItem {
        if #available(macOS 14.0, *) {
            return NSMenuItem.sectionHeader(title: title)
        }
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        updateUI()
    }

    // MARK: - Actions

    @objc private func startIndefinitely() {
        startSession(duration: nil)
    }

    @objc private func startPreset(_ sender: NSMenuItem) {
        startSession(duration: TimeInterval(sender.tag * 60))
    }

    @objc private func startCustom() {
        guard let minutes = promptForCustomMinutes(), minutes > 0 else { return }
        startSession(duration: TimeInterval(minutes * 60))
    }

    @objc private func endSessionClicked() {
        endSession()
    }

    /// "Settings…" in both menus and ⌘,: the window, on General.
    @objc func showSettings() {
        let controller = settingsWindow ?? SettingsWindowController(
            presence: presence,
            updater: updater,
            sounds: Self.systemSounds,
            rules: RulesViewController(
                rules: rules,
                onChange: { [weak self] in
                    self?.rules = $0
                    self?.reevaluateRules()
                },
                readNetwork: { [weak self] in self?.readCurrentNetwork($0) }
            ),
            settingChanged: { [weak self] in self?.settingChanged($0) }
        )
        settingsWindow = controller
        controller.show()
    }

    /// A Sessions setting changed in the Settings window, which stored it.
    private func settingChanged(_ key: String) {
        if key == DefaultsKey.keepDisplayAwake, isActive {  // rule holds use their own action
            assertion.acquire(keepDisplayAwake: keepDisplayAwake)
        }
        if key == DefaultsKey.completionSound {
            playCompletionSound()  // preview
        }
        updateUI()
    }

    /// Calls `handler` with the joined network's name, asking for Location permission first if needed.
    private func readCurrentNetwork(_ handler: @escaping (String) -> Void) {
        if let ssid = AwakeRules.currentSSID {
            handler(ssid)
            return
        }
        let manager = locationManager ?? CLLocationManager()
        if manager.authorizationStatus == .notDetermined {
            // macOS only reveals the SSID to apps with Location permission; retry once the user answers.
            pendingNetworkHandler = handler
            locationManager = manager
            manager.delegate = self
            NSApp.activate(ignoringOtherApps: true)
            manager.requestWhenInUseAuthorization()
            return
        }
        let detail = ![.denied, .restricted].contains(manager.authorizationStatus)
            ? "Make sure Wi-Fi is on and joined to a network, then try again."
            : "macOS only shows the Wi-Fi network name to apps with Location permission. Turn on Doorstop in System Settings > Privacy & Security > Location Services, then try again."
        showError("Couldn't read the current Wi-Fi network.", detail: detail)
    }

    // MARK: - Session

    private func startSession(duration: TimeInterval?) {
        guard assertion.acquire(keepDisplayAwake: keepDisplayAwake) else {
            showError("macOS refused to keep the Mac awake.", detail: "The power assertion could not be created.")
            return
        }
        isActive = true
        endDate = duration.map { Date().addingTimeInterval($0) }

        ticker?.invalidate()
        if endDate != nil {
            let timer = Timer(timeInterval: 1, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
            timer.tolerance = 0.1
            // .common so the countdown keeps updating while the menu is open.
            RunLoop.main.add(timer, forMode: .common)
            ticker = timer
        }
        updateUI()
    }

    private func endSession() {
        ticker?.invalidate()
        ticker = nil
        assertion.release()
        isActive = false
        endDate = nil
        reevaluateRules()  // a rule may keep the Mac awake after the session
        updater.installIfWaiting()
    }

    /// Holds or releases the assertion for the rules. A manual session owns the assertion while active.
    private func reevaluateRules() {
        let rules = self.rules
        let needsWiFi = rules.contains { $0.enabled && $0.wifi != .any }
        let match = AwakeRules.matchingAction(
            rules: rules,
            onBattery: AwakeRules.onBattery,
            wifiJoined: needsWiFi && AwakeRules.wifiJoined,
            ssid: needsWiFi ? AwakeRules.currentSSID : nil,
            now: Date(),
            calendar: .current
        )
        autoHoldReason = match?.reason
        if !isActive {
            if let match {
                if !assertion.isHeld || assertion.keepsDisplayAwake != match.keepDisplayAwake {
                    assertion.acquire(keepDisplayAwake: match.keepDisplayAwake)
                }
            } else {
                assertion.release()
            }
        }
        updateUI()
    }

    @objc private func tick() {
        if let endDate, endDate.timeIntervalSinceNow <= 0 {
            endSession()
            playCompletionSound()
        } else {
            updateUI()
        }
    }

    // MARK: - UI

    private func updateUI() {
        guard let button = statusItem?.button else { return }

        button.image = assertion.isHeld ? activeIcon : inactiveIcon

        let remaining = endDate.map { max(0, $0.timeIntervalSinceNow) }
        if let remaining, showCountdown {
            button.attributedTitle = NSAttributedString(
                string: " " + Self.format(remaining),
                attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)]
            )
        } else {
            button.attributedTitle = NSAttributedString(string: "")
        }

        if !isActive, assertion.isHeld, let autoHoldReason {
            statusLine = "Awake — \(autoHoldReason)"
            button.toolTip = "Doorstop: awake \(autoHoldReason)"
        } else if !isActive {
            statusLine = "Session inactive"
            button.toolTip = "Doorstop: inactive"
        } else if let remaining, let endDate {
            let endTime = endDate.formatted(date: .omitted, time: .shortened)
            statusLine = "Active — \(Self.format(remaining)) left (until \(endTime))"
            button.toolTip = "Doorstop: \(Self.format(remaining)) remaining"
        } else {
            statusLine = "Active — indefinitely"
            button.toolTip = "Doorstop: active indefinitely"
        }

        for menu in liveSessionMenus {  // the status line, then End Session
            menu.items[0].title = statusLine
            menu.items[1].isEnabled = isActive
        }
    }

    private func playCompletionSound() {
        currentSound?.stop()
        currentSound = completionSound.isEmpty ? nil : NSSound(named: NSSound.Name(completionSound))
        currentSound?.play()
    }

    // MARK: - Dialogs

    private func promptForCustomMinutes() -> Int? {
        NSApp.activate(ignoringOtherApps: true)

        let alert = NSAlert()
        alert.messageText = "Custom Duration"
        alert.informativeText = "Keep the Mac awake for:"
        alert.addButton(withTitle: "Start")
        alert.addButton(withTitle: "Cancel")

        let hoursField = numberField(placeholder: "0")
        let minutesField = numberField(placeholder: "30")
        let row = NSStackView(views: [
            hoursField, NSTextField(labelWithString: "hours"),
            minutesField, NSTextField(labelWithString: "minutes"),
        ])
        row.spacing = 6
        row.frame = NSRect(x: 0, y: 0, width: 240, height: 24)
        alert.accessoryView = row
        alert.window.initialFirstResponder = minutesField

        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        let hours = Int(hoursField.stringValue.trimmingCharacters(in: .whitespaces)) ?? 0
        let minutes = Int(minutesField.stringValue.trimmingCharacters(in: .whitespaces))
            ?? (hoursField.stringValue.isEmpty ? 30 : 0)
        let total = max(0, hours) * 60 + max(0, minutes)
        return total > 0 ? total : nil
    }

    private func numberField(placeholder: String) -> NSTextField {
        let field = NSTextField(string: "")
        field.placeholderString = placeholder
        field.alignment = .right
        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(equalToConstant: 48).isActive = true
        return field
    }

    private func showError(_ message: String, detail: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = message
        alert.informativeText = detail
        alert.runModal()
    }

    // MARK: - Formatting

    static func format(_ interval: TimeInterval) -> String {
        let total = Int(interval.rounded(.up))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }

    static func describe(minutes: Int) -> String {
        if minutes < 60 { return "\(minutes) minutes" }
        let hours = minutes / 60
        return hours == 1 ? "1 hour" : "\(hours) hours"
    }
}

extension AppDelegate: @preconcurrency CLLocationManagerDelegate {
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard let handler = pendingNetworkHandler, manager.authorizationStatus != .notDetermined else { return }
        pendingNetworkHandler = nil
        readCurrentNetwork(handler)
    }
}
