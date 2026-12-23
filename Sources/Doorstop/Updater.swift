import AppKit
import DevonshireKit
import Sparkle

/// Sparkle, fed from the appcast at `SUFeedURL` (Resources/Info.plist). Sparkle shows its own
/// windows; this starts it, backs the General tab's update rows and picks the update channels.
@MainActor
final class Updater: NSObject, ObservableObject, SPUUpdaterDelegate {
    private static let betaKey = "updates.beta"

    /// What Sparkle reports; `state(_:after:at:)` turns each into the General tab's state.
    /// `held` is a downloaded update whose install waits for `canInstall`.
    enum Event {
        case started, checking, found(String), held(String), installing(String), finished(NSError?)
    }

    /// "1.0.0 (34)"; nil outside a built Doorstop.app (`swift run`), where Sparkle isn't started.
    let label: String? = {
        let bundle = Bundle.main
        guard bundle.bundleURL.pathExtension == "app" else { return nil }
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        return "\(version) (\(bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"))"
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
        state = Self.state(state, after: .started)
    }

    /// Sparkle's own "Check for Updates" window.
    func check() {
        guard let controller else { return }
        // During a session (its update window open, a download, a held install) Sparkle starts no check;
        // it only brings its window forward, so the state stays what it is.
        if !controller.updater.sessionInProgress { state = Self.state(state, after: .checking) }
        controller.updater.checkForUpdates()
    }

    /// Installs an update that was downloaded while installing had to wait.
    func installIfWaiting() {
        guard canInstall(), let waiting = waitingInstall else { return }
        waitingInstall = nil
        state = Self.state(state, after: .installing(waiting.latest))
        waiting.install()
    }

    nonisolated static func state(_ state: UpdateState, after event: Event, at now: Date = Date()) -> UpdateState {
        switch event {
        case .started: return .idle
        case .checking: return .checking
        case .found(let latest): return .available(latest: latest)
        case .held(let latest): return .waiting(latest: latest)
        case .installing(let latest): return .installing(latest: latest)
        case .finished(let error?) where error.domain == SUSparkleErrorDomain && error.code == Int(SUError.noUpdateError.rawValue):
            return .upToDate(checkedAt: now)
        // Cancelling the install at the quit prompt isn't a failure: the update is still there.
        case .finished(let error?) where error.domain == SUSparkleErrorDomain && error.code == Int(SUError.installationCanceledError.rawValue):
            if case .installing(let latest) = state { return .available(latest: latest) }
            return state
        case .finished(let error?): return .failed(message: error.localizedDescription)
        // A cycle that ends quietly leaves what it found (an update dismissed in Sparkle's window stays available).
        case .finished(nil): return state == .checking ? .idle : state
        }
    }

    func allowedChannels(for updater: SPUUpdater) -> Set<String> {
        UserDefaults.standard.bool(forKey: Self.betaKey) ? ["beta"] : []
    }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        state = Self.state(state, after: .found(item.displayVersionString))
    }

    func updater(_ updater: SPUUpdater, willInstallUpdate item: SUAppcastItem) {
        state = Self.state(state, after: .installing(item.displayVersionString))
    }

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: (any Error)?) {
        state = Self.state(state, after: .finished(error as NSError?))
    }

    /// A menu-bar app rarely quits, so an update downloaded in the background installs (and
    /// Doorstop reopens) at once, or when the running session ends.
    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem, immediateInstallationBlock immediateInstallHandler: @escaping () -> Void) -> Bool {
        waitingInstall = (item.displayVersionString, immediateInstallHandler)
        state = Self.state(state, after: .held(item.displayVersionString))
        installIfWaiting()
        return true
    }
}
