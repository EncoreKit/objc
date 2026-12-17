import Foundation
import Encore

/// One event from `Encore.outcomes`, delivered to the block of `-[EncoreClient observeOutcomes:]`.
@objc(EncorePlacementOutcome)
public final class EncorePlacementOutcome: NSObject {
    @objc public let kind: EncoreOutcomeKind
    /// The placement whose flow ended. Set for `EncoreOutcomeKindPresentation`.
    @objc public let placementId: String?
    /// The same result `showWithCompletion:` delivers. Set for `EncoreOutcomeKindPresentation`.
    @objc public let result: EncorePresentationResult?
    /// The verified claim's transaction. Set for `EncoreOutcomeKindStrictUnlockVerified`, which means the
    /// entitlements are refreshed: check the grant with `-[EncoreClient isActive:scope:completion:]`.
    @objc public let transactionId: String?

    /// Nil for a case newer than this bridge; `observeOutcomes:` skips it.
    internal init?(_ swift: PlacementOutcome, unlockMode: UnlockMode) {
        switch swift {
        case let .presentation(placementId, result):
            kind = .presentation
            self.placementId = placementId
            self.result = EncorePresentationResult(result, unlockMode: unlockMode)
            transactionId = nil
        case let .strictUnlockVerified(transactionId):
            kind = .strictUnlockVerified
            placementId = nil
            result = nil
            self.transactionId = transactionId
        @unknown default:
            return nil
        }
        super.init()
    }
}

/// Returned by `-[EncoreClient observeOutcomes:]`. Call `cancel` to stop the block.
/// Releasing it does not stop the block.
@objc(EncoreOutcomeObserver)
public final class EncoreOutcomeObserver: NSObject {
    private let task: Task<Void, Never>

    internal init(_ task: Task<Void, Never>) {
        self.task = task
        super.init()
    }

    @objc public func cancel() { task.cancel() }
}
