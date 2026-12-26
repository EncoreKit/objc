import Foundation
import UIKit
import Encore

/// A placement to present. Get one from `-[EncoreClient placement:]`.
/// Every setter returns the builder, so calls chain, and the last call of each setter wins.
@objc(EncorePlacementBuilder)
public final class EncorePlacementBuilder: NSObject {
    /// What the setters recorded, applied to EncoreKit's builder when it is made.
    internal struct Settings {
        var useCase: EncoreUseCase?
        var headline: String?
        var subheadline: String?
        var cta: String?
        var decline: String?
        var badge: String?
        var appearance: AppearanceConfig?
        var moment: Moment?
        var location: PlacementLocation?
        var trigger: TriggerStyle?
        var onLoading: ((Bool) -> Void)?
    }

    private let id: String?
    /// Setters may be called from any thread, so every read and write of `settings` goes through `lock`.
    private let lock = NSLock()
    private var settings = Settings()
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

    private func update(_ change: (inout Settings) -> Void) -> EncorePlacementBuilder {
        lock.lock()
        change(&settings)
        lock.unlock()
        return self
    }

    /// The settings recorded so far, read under the lock.
    internal var currentSettings: Settings {
        lock.lock()
        defer { lock.unlock() }
        return settings
    }

    /// The use case selected so far.
    internal var currentUseCase: EncoreUseCase? { currentSettings.useCase }

    // MARK: - Setters

    /// Selects the use case for this presentation (default: reduce churn).
    /// `[[[EncoreClient shared] placement:@"level_end"] useCase:EncoreUseCaseRewardUsers]`.
    @objc(useCase:) @discardableResult
    public func useCase(_ useCase: EncoreUseCase) -> EncorePlacementBuilder { update { $0.useCase = useCase } }

    /// Overrides the sheet's headline copy. A served layout shows it only where it places a headline.
    @objc(headline:) @discardableResult
    public func headline(_ text: String) -> EncorePlacementBuilder { update { $0.headline = text } }

    /// Overrides the sheet's subheadline copy, with the same rule as `headline:`.
    @objc(subheadline:) @discardableResult
    public func subheadline(_ text: String) -> EncorePlacementBuilder { update { $0.subheadline = text } }

    /// Overrides the main button's label. Reward users only.
    @objc(cta:) @discardableResult
    public func cta(_ text: String) -> EncorePlacementBuilder { update { $0.cta = text } }

    /// Overrides the decline button's label, such as "No thanks". Reward users only.
    @objc(decline:) @discardableResult
    public func decline(_ text: String) -> EncorePlacementBuilder { update { $0.decline = text } }

    /// Overrides the badge on the highlighted offer. Reward users only.
    @objc(badge:) @discardableResult
    public func badge(_ text: String) -> EncorePlacementBuilder { update { $0.badge = text } }

    /// Your brand colours and fonts for this presentation. Read when this is called.
    @objc(appearance:) @discardableResult
    public func appearance(_ appearance: EncoreAppearance) -> EncorePlacementBuilder {
        let swift = appearance.swift
        return update { $0.appearance = swift }
    }

    /// Why your app shows offers now, such as `[EncoreMoment streak:7]`.
    @objc(moment:) @discardableResult
    public func moment(_ moment: EncoreMoment) -> EncorePlacementBuilder { update { $0.moment = moment.swift } }

    /// Where this placement sits in your app. Optional.
    @objc(location:) @discardableResult
    public func location(_ location: EncorePlacementLocation) -> EncorePlacementBuilder {
        update { $0.location = location.swift }
    }

    /// Your own launcher that opened this placement. Optional.
    @objc(trigger:) @discardableResult
    public func trigger(_ style: EncoreTriggerStyle) -> EncorePlacementBuilder { update { $0.trigger = style.swift } }

    /// Calls `handler` on the main thread with YES when loading starts and NO when it stops,
    /// so you can show your own spinner.
    @objc(onLoadingStateChange:) @discardableResult
    public func onLoadingStateChange(_ handler: @escaping (Bool) -> Void) -> EncorePlacementBuilder {
        update { $0.onLoading = handler }
    }

    // MARK: - EncoreKit builder

    /// The Swift builder for this presentation, with every recorded setting. Main actor only.
    @MainActor
    private func makeBuilder(_ s: Settings) -> any PlacementBuilderProtocol {
        var builder = makeSwiftBuilder(id)
        if let v = s.useCase { builder = builder.useCase(v.swift) }
        if let v = s.headline { builder = builder.headline(v) }
        if let v = s.subheadline { builder = builder.subheadline(v) }
        if let v = s.cta { builder = builder.cta(v) }
        if let v = s.decline { builder = builder.decline(v) }
        if let v = s.badge { builder = builder.badge(v) }
        if let v = s.appearance { builder = builder.appearance(v) }
        if let v = s.moment { builder = builder.moment(v) }
        if let v = s.location { builder = builder.location(v) }
        if let v = s.trigger { builder = builder.trigger(v) }
        if let handler = s.onLoading {
            builder = builder.onLoadingStateChange { loading in onMain { handler(loading) } }
        }
        return builder
    }

    private func wrap(_ result: PresentationResult,
                      _ completion: @escaping (EncorePresentationResult?, NSError?) -> Void) {
        onMain {
            let wrapped = EncorePresentationResult(result, unlockMode: self.unlockMode())
            completion(wrapped, wrapped.error)
        }
    }

    // MARK: - Actions

    /// Presents the placement and calls `completion` once, on the main thread,
    /// when the flow ends (or at once when nothing is shown).
    ///
    /// `result` is never nil. `error` is non-nil only when `result.kind` is
    /// `EncorePresentationKindError` (for example `show` before configure).
    /// Unlock only on `EncorePresentationKindGranted`: with `EncoreUnlockModeStrict`
    /// an unverified claim comes back as `EncorePresentationKindPendingVerification`.
    @objc public func show(completion: @escaping (EncorePresentationResult?, NSError?) -> Void) {
        let s = currentSettings
        onMain {
            self.makeBuilder(s).show { result in self.wrap(result, completion) }
        }
    }

    /// Calls `completion` once, on the main thread, with whether to show your entry now: offers were found
    /// for the builder's use case and nothing holds this user out. NO on any failure. It runs EncoreKit's `load()`,
    /// so it holds the offers for `show` and logs experiment exposure as `show` does: ask when you decide to show.
    @objc(hasOffersWithCompletion:)
    public func hasOffers(completion: @escaping (Bool) -> Void) {
        let s = currentSettings
        Task { @MainActor in
            let available = await self.makeBuilder(s).hasOffers()
            completion(available)
        }
    }

    /// Loads this placement's offers ahead of `show`, so the sheet opens faster.
    @objc public func prefetch() {
        let s = currentSettings
        onMain { self.makeBuilder(s).prefetch() }
    }

    /// Builds the sheet as a view controller for you to present or embed, instead of `show`.
    /// `completion` runs once, on the main thread, with the controller, or nil when there is
    /// nothing to show. `result` then runs once, on the main thread, when the flow ends, with
    /// the same values `showWithCompletion:` delivers; on a nil controller it says why.
    @objc(makeViewControllerWithResult:completion:)
    public func makeViewController(result: @escaping (EncorePresentationResult?, NSError?) -> Void,
                                   completion: @escaping (UIViewController?) -> Void) {
        let s = currentSettings
        Task { @MainActor in
            let controller = await self.makeBuilder(s).makeViewController { r in self.wrap(r, result) }
            completion(controller)
        }
    }

    /// Fire-and-forget presentation. Obj-C: `[builder showAndForget];`
    @objc(showAndForget)
    public func fireAndForget() {
        let s = currentSettings
        onMain {
            self.makeBuilder(s).show { _ in }
        }
    }
}
