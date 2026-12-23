import DevonshireKit
import Foundation
import Sparkle
import Testing
@testable import Doorstop

private let now = Date(timeIntervalSinceReferenceDate: 0)

private func after(_ event: Updater.Event, from state: UpdateState = .idle) -> UpdateState {
    Updater.state(state, after: event, at: now)
}

// The test runner isn't a built Doorstop.app, so Sparkle never starts and nothing can change that.
@MainActor @Test func notABuiltAppIsUnsupported() {
    let updater = Updater()
    updater.start()
    updater.check()
    #expect(updater.state == .unsupported)
}

@Test func startedIsIdle() {
    #expect(after(.started, from: .unsupported) == .idle)
}

@Test func checkingShowsUntilTheCycleEnds() {
    #expect(after(.checking) == .checking)
    #expect(after(.finished(nil), from: .checking) == .idle)
    let noUpdate = NSError(domain: SUSparkleErrorDomain, code: Int(SUError.noUpdateError.rawValue))
    #expect(after(.finished(noUpdate), from: .checking) == .upToDate(checkedAt: now))
}

@Test func updateFoundIsAvailable() {
    #expect(after(.found("1.2")) == .available(latest: "1.2"))
    // Dismissing Sparkle's window ends the cycle without an error; the update is still there.
    #expect(after(.finished(nil), from: .available(latest: "1.2")) == .available(latest: "1.2"))
}

@Test func installHeldBackIsWaiting() {
    #expect(after(.held("1.2"), from: .available(latest: "1.2")) == .waiting(latest: "1.2"))
    #expect(after(.installing("1.2"), from: .waiting(latest: "1.2")) == .installing(latest: "1.2"))
}

@Test func cancelledInstallKeepsTheUpdate() {
    let cancelled = NSError(domain: SUSparkleErrorDomain, code: Int(SUError.installationCanceledError.rawValue))
    #expect(after(.finished(cancelled), from: .installing(latest: "1.2")) == .available(latest: "1.2"))
}

@Test func checkFailedShowsTheError() {
    let offline = NSError(domain: NSURLErrorDomain, code: NSURLErrorNotConnectedToInternet,
                          userInfo: [NSLocalizedDescriptionKey: "The Internet connection appears to be offline."])
    #expect(after(.finished(offline), from: .checking) == .failed(message: "The Internet connection appears to be offline."))
}
