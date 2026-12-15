import Foundation
import Encore

/// A placement to present. Get one from `-[EncoreClient placement:]`.
@objc(EncorePlacementBuilder)
public final class EncorePlacementBuilder: NSObject {
    private let id: String?

    internal init(id: String?) {
        self.id = (id?.isEmpty ?? true) ? nil : id
        super.init()
    }

    /// Presents the placement and calls `completion` once, on the main thread,
    /// when the flow ends (or at once when nothing is shown).
    ///
    /// `result` is never nil. `error` is non-nil only when `result.kind` is
    /// `EncorePresentationKindError` (for example `show` before configure).
    @objc public func show(completion: @escaping (EncorePresentationResult?, NSError?) -> Void) {
        let id = self.id
        onMain {
            Encore.placement(id).show { result in
                let wrapped = EncorePresentationResult(result)
                deliverOnMain { completion(wrapped, wrapped.error) }
            }
        }
    }

    /// Fire-and-forget presentation. Obj-C: `[builder showAndForget];`
    @objc(showAndForget)
    public func fireAndForget() {
        let id = self.id
        onMain {
            Encore.placement(id).show { _ in }
        }
    }
}

/// Calls `work` on the main thread: inline when already there, else async.
private func deliverOnMain(_ work: @escaping () -> Void) {
    if Thread.isMainThread {
        work()
    } else {
        DispatchQueue.main.async(execute: work)
    }
}
