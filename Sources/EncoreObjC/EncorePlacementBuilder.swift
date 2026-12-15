import Foundation
import Encore

/// A placement to present. Get one from `-[EncoreClient placement:]`.
@objc(EncorePlacementBuilder)
public final class EncorePlacementBuilder: NSObject {
    private let id: String?
    private var selectedUseCase: EncoreUseCase?

    internal init(id: String?) {
        self.id = (id?.isEmpty ?? true) ? nil : id
        super.init()
    }

    /// Selects the use case for this presentation (default: reduce churn).
    /// Returns the builder, so calls chain:
    /// `[[[EncoreClient shared] placement:@"level_end"] useCase:EncoreUseCaseRewardUsers]`.
    @objc(useCase:)
    @discardableResult
    public func useCase(_ useCase: EncoreUseCase) -> EncorePlacementBuilder {
        selectedUseCase = useCase
        return self
    }

    /// The Swift builder for this presentation. Main actor only.
    @MainActor
    private func makeBuilder(_ useCase: EncoreUseCase?) -> any PlacementBuilderProtocol {
        let builder = Encore.placement(id)
        guard let useCase else { return builder }
        return builder.useCase(useCase.swift)
    }

    /// Presents the placement and calls `completion` once, on the main thread,
    /// when the flow ends (or at once when nothing is shown).
    ///
    /// `result` is never nil. `error` is non-nil only when `result.kind` is
    /// `EncorePresentationKindError` (for example `show` before configure).
    @objc public func show(completion: @escaping (EncorePresentationResult?, NSError?) -> Void) {
        let useCase = selectedUseCase
        onMain {
            self.makeBuilder(useCase).show { result in
                let wrapped = EncorePresentationResult(result)
                deliverOnMain { completion(wrapped, wrapped.error) }
            }
        }
    }

    /// Fire-and-forget presentation. Obj-C: `[builder showAndForget];`
    @objc(showAndForget)
    public func fireAndForget() {
        let useCase = selectedUseCase
        onMain {
            self.makeBuilder(useCase).show { _ in }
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
