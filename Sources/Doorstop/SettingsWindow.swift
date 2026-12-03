import AppKit
import DevonshireKit
import SwiftUI

/// Doorstop's only window: the kit's Settings panel with General, Sessions and Rules. While it's
/// open Doorstop is in the Dock and shows its main menu (`AppPresence`).
@MainActor
final class SettingsWindowController: NSWindowController, NSWindowDelegate, ObservableObject {
    static let general = "general"

    @Published var tab = general
    /// The login item's switch. It changes only once macOS has made the change, so a failure leaves it where it was.
    @Published private(set) var launchAtLogin = LoginItem.isEnabled
    private let presence: AppPresence
    /// Kept for its view's table, whose data source and actions it is.
    private let rules: RulesViewController

    /// `settingChanged` gets the defaults key of a Sessions setting the window changed.
    init(presence: AppPresence, updater: Updater, sounds: [String], rules: RulesViewController, settingChanged: @escaping (String) -> Void) {
        self.presence = presence
        self.rules = rules
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 480),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        // The panel's page colour runs to the top under the traffic lights; the title still names the window
        // in the Window menu and Mission Control. The content keeps below the title bar (its safe area).
        window.title = "Doorstop"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.backgroundColor = NSColor(KitColor.page)
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 600, height: 400)
        super.init(window: window)
        window.delegate = self
        window.contentView = NSHostingView(rootView: SettingsView(
            controller: self, presence: presence, updater: updater, sounds: sounds, rules: rules.view, settingChanged: settingChanged
        ))
        window.center()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// Shows the window on General, as "Settings…" does wherever it was left.
    func show() {
        tab = Self.general
        launchAtLogin = LoginItem.isEnabled  // it may have changed in System Settings
        presence.windowOpened()
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
    }

    func windowWillClose(_ notification: Notification) {
        presence.windowClosed()
    }

    fileprivate func setLaunchAtLogin(_ on: Bool) {
        do {
            try LoginItem.setEnabled(on)
        } catch {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "Couldn't change the login item setting."
            alert.informativeText = error.localizedDescription
            if let window { alert.beginSheetModal(for: window) }
        }
        launchAtLogin = LoginItem.isEnabled
    }
}

/// The panel itself. The Sessions settings are read and written under AppDelegate's defaults keys.
private struct SettingsView: View {
    @ObservedObject var controller: SettingsWindowController
    @ObservedObject var presence: AppPresence
    @ObservedObject var updater: Updater
    let sounds: [String]
    let rules: NSView
    let settingChanged: (String) -> Void

    @AppStorage(AppDelegate.DefaultsKey.keepDisplayAwake) private var keepDisplayAwake = true
    @AppStorage(AppDelegate.DefaultsKey.showCountdown) private var showCountdown = true
    @AppStorage(AppDelegate.DefaultsKey.completionSound) private var completionSound = "Glass"
    /// How far below the panel's top the Rules tab starts. Measured once: scrolling moves it, the layout doesn't.
    @State private var rulesTop: CGFloat?

    var body: some View {
        GeometryReader { panel in
            SettingsPanel(tabs: [
                SettingsTab(id: SettingsWindowController.general, title: KitCopyText.labelGeneral) { general },
                SettingsTab(id: "sessions", title: "Sessions") { sessions },
                SettingsTab(id: "rules", title: "Rules") { rulesTab(panelHeight: panel.size.height) },
            ], selection: $controller.tab)
        }
        .coordinateSpace(name: RulesTop.space)
        .onPreferenceChange(RulesTop.self) { top in
            if rulesTop == nil, let top { rulesTop = top }
        }
    }

    /// The rules fill the panel down to its bottom padding, so the table grows with the window.
    private func rulesTab(panelHeight: CGFloat) -> some View {
        RulesTab(view: rules)
            .frame(height: max(220, panelHeight - (rulesTop ?? panelHeight) - KitMetric.settingsPaddingBottom))
            .background(GeometryReader {
                Color.clear.preference(key: RulesTop.self, value: $0.frame(in: .named(RulesTop.space)).minY)
            })
    }

    private var general: some View {
        GeneralSettings(
            app: "Doorstop",
            launchAtLogin: Binding(get: { controller.launchAtLogin }, set: { controller.setLaunchAtLogin($0) }),
            launchAtLoginHelp: "Starts when you log in, so your rules keep working after a restart.",
            showDockIcon: $presence.showDockIcon,
            showMenuBarIcon: $presence.showMenuBarIcon,
            updates: UpdateRows(
                version: updater.label ?? "", state: updater.state,
                automatic: $updater.automaticallyUpdates, beta: $updater.beta,
                when: " when no session is running", waitFor: "the session ends",
                checkNow: { updater.check() }
            )
        ) {}
    }

    @ViewBuilder private var sessions: some View {
        SettingsRow("Keep display awake",
                    help: "For sessions. When off, the screen may sleep but the Mac itself stays awake. Rules use their own setting.") {
            Toggle("Keep display awake", isOn: $keepDisplayAwake).toggleStyle(KitToggleStyle())
        }
        .onChange(of: keepDisplayAwake) { _ in settingChanged(AppDelegate.DefaultsKey.keepDisplayAwake) }
        SettingsRow("Show countdown in menu bar", help: "Shows the time left beside the door during a timed session.") {
            Toggle("Show countdown in menu bar", isOn: $showCountdown).toggleStyle(KitToggleStyle())
        }
        .onChange(of: showCountdown) { _ in settingChanged(AppDelegate.DefaultsKey.showCountdown) }
        SettingsRow("Completion sound", help: "Plays when a timed session ends.") {
            Picker("Completion sound", selection: $completionSound) {
                Text("None").tag("")
                Divider()
                ForEach(sounds, id: \.self) { Text($0).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
        }
        .onChange(of: completionSound) { _ in settingChanged(AppDelegate.DefaultsKey.completionSound) }
    }
}

private struct RulesTop: PreferenceKey {
    static let space = "panel"
    static let defaultValue: CGFloat? = nil
    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) { value = value ?? nextValue() }
}

/// The rules table, an AppKit view, inside the SwiftUI panel.
private struct RulesTab: NSViewRepresentable {
    let view: NSView
    func makeNSView(context: Context) -> NSView { view }
    func updateNSView(_ view: NSView, context: Context) {}
}
