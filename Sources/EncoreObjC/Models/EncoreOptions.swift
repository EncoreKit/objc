import Foundation
import Encore

/// Wrapper for `Encore.Options`: log level and unlock mode.
@objc(EncoreOptions)
public final class EncoreOptions: NSObject {
    @objc public var logLevel: EncoreLogLevel
    @objc public var unlockMode: EncoreUnlockMode

    @objc public override init() {
        self.logLevel = .none
        self.unlockMode = .optimistic
        super.init()
    }

    @objc public init(logLevel: EncoreLogLevel, unlockMode: EncoreUnlockMode) {
        self.logLevel = logLevel
        self.unlockMode = unlockMode
        super.init()
    }
}
