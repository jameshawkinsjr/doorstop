import AppKit
import Sparkle

/// Sparkle, fed from the appcast at `SUFeedURL` (Resources/Info.plist). Sparkle shows its own
/// windows; this starts it, backs the menu's Updates items and picks the update channels.
@MainActor
final class Updater: NSObject, SPUUpdaterDelegate {
    private static let betaKey = "updates.beta"

    /// "1.0.0 (34)"; nil outside a built Doorstop.app (`swift run`), where Sparkle isn't started.
    let label: String? = {
        let bundle = Bundle.main
        guard bundle.bundleURL.pathExtension == "app" else { return nil }
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        return "\(version) (\(bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"))"
    }()
    private var controller: SPUStandardUpdaterController?
    /// Sparkle's go-ahead for a downloaded update, held while `canInstall` says no.
    private var waitingInstall: (() -> Void)?
    /// False while a restart would cut something short (a running session).
    var canInstall: () -> Bool = { true }

    override init() {
        super.init()
        if label != nil {
            controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: nil)
        }
    }

    var isRunning: Bool { controller != nil }

    var automaticallyUpdates: Bool {
        get { controller?.updater.automaticallyDownloadsUpdates ?? false }
        set { controller?.updater.automaticallyDownloadsUpdates = newValue }
    }

    var beta: Bool {
        get { UserDefaults.standard.bool(forKey: Self.betaKey) }
        set {
            UserDefaults.standard.set(newValue, forKey: Self.betaKey)
            controller?.updater.resetUpdateCycleAfterShortDelay()
        }
    }

    func start() { controller?.startUpdater() }

    /// Sparkle's own "Check for Updates" window.
    func check() { controller?.updater.checkForUpdates() }

    /// Installs an update that was downloaded while installing had to wait.
    func installIfWaiting() {
        guard canInstall(), let install = waitingInstall else { return }
        waitingInstall = nil
        install()
    }

    func allowedChannels(for updater: SPUUpdater) -> Set<String> {
        UserDefaults.standard.bool(forKey: Self.betaKey) ? ["beta"] : []
    }

    /// A menu-bar app rarely quits, so an update downloaded in the background installs (and
    /// Doorstop reopens) at once, or when the running session ends.
    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem, immediateInstallationBlock immediateInstallHandler: @escaping () -> Void) -> Bool {
        waitingInstall = immediateInstallHandler
        installIfWaiting()
        return true
    }
}
