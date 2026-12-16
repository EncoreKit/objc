import Foundation
import Encore

/// A placement to present. Get one from `-[EncoreClient placement:]`.
@objc(EncorePlacementBuilder)
public final class EncorePlacementBuilder: NSObject {
    private let id: String?
    /// `useCase(_:)` may be called from any thread, so every read and write of
    /// the selected use case goes through `lock`.
    private let lock = NSLock()
    private var selectedUseCase: EncoreUseCase?
    /// Makes EncoreKit's builder for a placement id. Main actor only.
    private let makeSwiftBuilder: @MainActor (String?) -> any PlacementBuilderProtocol
    /// The unlock mode EncoreKit was configured with, read when a result arrives. Main actor only.
    private let unlockMode: @MainActor () -> UnlockMode

    internal init(id: String?,
                  makeSwiftBuilder: @escaping @MainActor (String?) -> any PlacementBuilderProtocol = { Encore.placement($0) },
                  unlockMode: @escaping @MainActor () -> UnlockMode = { EncoreClient.shared.configuredUnlockMode }) {
        self.id = (id?.isEmpty ?? true) ? nil : id
        self.makeSwiftBuilder = makeSwiftBuilder
        self.unlockMode = unlockMode
        super.init()
    }

    /// Selects the use case for this presentation (default: reduce churn).
    /// Returns the builder, so calls chain:
    /// `[[[EncoreClient shared] placement:@"level_end"] useCase:EncoreUseCaseRewardUsers]`.
    @objc(useCase:)
    @discardableResult
    public func useCase(_ useCase: EncoreUseCase) -> EncorePlacementBuilder {
        lock.lock()
        selectedUseCase = useCase
        lock.unlock()
        return self
    }

    /// The use case selected so far, read under the lock.
    internal var currentUseCase: EncoreUseCase? {
        lock.lock()
        defer { lock.unlock() }
        return selectedUseCase
    }

    /// The Swift builder for this presentation. Main actor only.
    @MainActor
    private func makeBuilder(_ useCase: EncoreUseCase?) -> any PlacementBuilderProtocol {
        let builder = makeSwiftBuilder(id)
        guard let useCase else { return builder }
        return builder.useCase(useCase.swift)
    }

    /// Presents the placement and calls `completion` once, on the main thread,
    /// when the flow ends (or at once when nothing is shown).
    ///
    /// `result` is never nil. `error` is non-nil only when `result.kind` is
    /// `EncorePresentationKindError` (for example `show` before configure).
    /// Unlock only on `EncorePresentationKindGranted`: with `EncoreUnlockModeStrict`
    /// an unverified claim comes back as `EncorePresentationKindPendingVerification`.
    @objc public func show(completion: @escaping (EncorePresentationResult?, NSError?) -> Void) {
        let useCase = currentUseCase
        onMain {
            self.makeBuilder(useCase).show { result in
                onMain {
                    let wrapped = EncorePresentationResult(result, unlockMode: self.unlockMode())
                    completion(wrapped, wrapped.error)
                }
            }
        }
    }

    /// Calls `completion` once, on the main thread, with whether `show` would find reward offers now.
    /// Always NO for the default reduce-churn use case and on any failure, so select `EncoreUseCaseRewardUsers` first.
    @objc(hasOffersWithCompletion:)
    public func hasOffers(completion: @escaping (Bool) -> Void) {
        let useCase = currentUseCase
        Task { @MainActor in
            let available = await self.makeBuilder(useCase).hasOffers()
            completion(available)
        }
    }

    /// Fire-and-forget presentation. Obj-C: `[builder showAndForget];`
    @objc(showAndForget)
    public func fireAndForget() {
        let useCase = currentUseCase
        onMain {
            self.makeBuilder(useCase).show { _ in }
        }
    }
}
