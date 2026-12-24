#if !STORE_BUILD
import DevonshireKit
import Foundation
import Sparkle
import Testing
@testable import Doorstop

// The test runner isn't a built Doorstop.app, so Sparkle never starts and nothing can change that.
@MainActor @Test func notABuiltAppIsUnsupported() {
    let updater = Updater()
    updater.start()
    updater.check()
    #expect(updater.state == .unsupported)
}

@Test func sparkleErrorsBecomeOutcomes() {
    #expect(Updater.outcome(nil) == .finished)
    let noUpdate = NSError(domain: SUSparkleErrorDomain, code: Int(SUError.noUpdateError.rawValue))
    #expect(Updater.outcome(noUpdate) == .noUpdate)
    let cancelled = NSError(domain: SUSparkleErrorDomain, code: Int(SUError.installationCanceledError.rawValue))
    #expect(Updater.outcome(cancelled) == .installDeclined)
}

@Test func otherErrorsFailWithTheirText() {
    let offline = NSError(domain: NSURLErrorDomain, code: NSURLErrorNotConnectedToInternet,
                          userInfo: [NSLocalizedDescriptionKey: "The Internet connection appears to be offline."])
    #expect(Updater.outcome(offline) == .failed(message: "The Internet connection appears to be offline."))
    // Another domain can share Sparkle's codes, so the code alone doesn't count as no update.
    let shared = NSError(domain: NSURLErrorDomain, code: Int(SUError.noUpdateError.rawValue))
    #expect(Updater.outcome(shared) == .failed(message: shared.localizedDescription))
}
#endif
