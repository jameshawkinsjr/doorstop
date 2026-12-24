#if STORE_BUILD
import AppKit

/// A store build has no updater: the App Store updates Doorstop. These are the calls AppDelegate makes, doing nothing.
@MainActor
final class Updater: ObservableObject {
    var canInstall: () -> Bool = { true }
    func start() {}
    func installIfWaiting() {}
}
#else
import AppKit
import DevonshireKit
import Sparkle

/// Sparkle, fed from the appcast at `SUFeedURL` (Resources/Info.plist). Sparkle shows its own
/// windows; this starts it, backs the General tab's update rows and picks the update channels.
@MainActor
final class Updater: NSObject, ObservableObject, SPUUpdaterDelegate {
    private static let betaKey = "updates.beta"

    /// "1.0.0 (34)"; nil outside a built Doorstop.app (`swift run`), where Sparkle isn't started.
    let label: String? = {
        let bundle = Bundle.main
        guard bundle.bundleURL.pathExtension == "app" else { return nil }
        return KitCopy.versionLabel(bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?",
                                    build: bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String)
    }()
    /// Unsupported until Sparkle starts, which it only does in a built app.
    @Published private(set) var state = UpdateState.unsupported
    private var controller: SPUStandardUpdaterController?
    /// Sparkle's go-ahead for a downloaded update and its version, held while `canInstall` says no.
    private var waitingInstall: (latest: String, install: () -> Void)?
    /// False while a restart would cut something short (a running session).
    var canInstall: () -> Bool = { true }

    override init() {
        super.init()
        if label != nil {
            controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: nil)
        }
    }

    var automaticallyUpdates: Bool {
        get { controller?.updater.automaticallyDownloadsUpdates ?? false }
        set {
            objectWillChange.send()
            controller?.updater.automaticallyDownloadsUpdates = newValue
        }
    }

    var beta: Bool {
        get { UserDefaults.standard.bool(forKey: Self.betaKey) }
        set {
            objectWillChange.send()
            UserDefaults.standard.set(newValue, forKey: Self.betaKey)
            controller?.updater.resetUpdateCycleAfterShortDelay()
        }
    }

    func start() {
        guard let controller else { return }
        controller.startUpdater()
        state = .idle
    }

    /// Sparkle's own "Check for Updates" window.
    func check() {
        guard let controller else { return }
        state = UpdateReducer.beforeCheck(state, canCheck: controller.updater.canCheckForUpdates,
                                          sessionInProgress: controller.updater.sessionInProgress)
        controller.updater.checkForUpdates()
    }

    /// Installs an update that was downloaded while installing had to wait.
    func installIfWaiting() {
        guard canInstall(), let waiting = waitingInstall else { return }
        waitingInstall = nil
        state = .installing(latest: waiting.latest)
        waiting.install()
    }

    /// Sparkle's error as the kit's outcome. Only Sparkle's own codes count: another domain can share one.
    nonisolated static func outcome(_ error: NSError?) -> UpdateOutcome {
        guard let error else { return .finished }
        let sparkle = error.domain == SUSparkleErrorDomain
        if sparkle && error.code == Int(SUError.noUpdateError.rawValue) { return .noUpdate }
        // Cancelling the install at the quit prompt isn't a failure: the update is still there.
        if sparkle && error.code == Int(SUError.installationCanceledError.rawValue) { return .installDeclined }
        return .failed(message: error.localizedDescription)
    }

    private static func latest(_ item: SUAppcastItem) -> String {
        KitCopy.versionLabel(item.displayVersionString, build: item.versionString)
    }

    func allowedChannels(for updater: SPUUpdater) -> Set<String> {
        UserDefaults.standard.bool(forKey: Self.betaKey) ? ["beta"] : []
    }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        state = .available(latest: Self.latest(item))
    }

    func updater(_ updater: SPUUpdater, willInstallUpdate item: SUAppcastItem) {
        state = .installing(latest: Self.latest(item))
    }

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: (any Error)?) {
        state = UpdateReducer.afterCheck(Self.outcome(error as NSError?), was: state)
    }

    /// A menu-bar app rarely quits, so an update downloaded in the background installs (and
    /// Doorstop reopens) at once, or when the running session ends.
    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem, immediateInstallationBlock immediateInstallHandler: @escaping () -> Void) -> Bool {
        let latest = Self.latest(item)
        waitingInstall = (latest, immediateInstallHandler)
        state = .waiting(latest: latest)
        installIfWaiting()
        return true
    }
}
#endif
