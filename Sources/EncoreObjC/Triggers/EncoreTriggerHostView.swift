import UIKit
import Encore

/// The Obj-C face of EncoreKit's `EncoreTriggerView`: one of EncoreKit's trigger views,
/// pinned to this view's edges, so the pins carry its size. Pin the width; leave the height free. Use a subclass, `EncoreGiftsButtonView` or `EncoreClaimReminderView`.
/// A `UIView`, so main thread only. Every property is settable at any time.
@MainActor
@objc(EncoreTriggerHostView)
public class EncoreTriggerHostView: UIView {
    internal let inner: EncoreTriggerView
    private let unlockMode: @MainActor () -> UnlockMode

    internal init(inner: EncoreTriggerView,
                  unlockMode: @escaping @MainActor () -> UnlockMode = { EncoreClient.shared.configuredUnlockMode }) {
        self.inner = inner
        self.unlockMode = unlockMode
        super.init(frame: .zero)
        inner.translatesAutoresizingMaskIntoConstraints = false
        addSubview(inner)
        NSLayoutConstraint.activate([
            inner.topAnchor.constraint(equalTo: topAnchor),
            inner.bottomAnchor.constraint(equalTo: bottomAnchor),
            inner.leadingAnchor.constraint(equalTo: leadingAnchor),
            inner.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    /// EncoreKit's generic trigger, for a trigger by its id, such as `@"giftsButton"`. Prefer the
    /// subclasses for the Gifts Button and the Claim Reminder.
    @objc(initWithTriggerId:placement:useCase:)
    public convenience init(triggerId: String, placement: String, useCase: EncoreUseCase) {
        self.init(inner: EncoreTriggerView(id: triggerId, placement: placement, useCase: useCase.swift))
    }

    /// The generic trigger for the reward users use case.
    @objc(initWithTriggerId:placement:)
    public convenience init(triggerId: String, placement: String) {
        self.init(triggerId: triggerId, placement: placement, useCase: .rewardUsers)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Use initWithPlacement:") }

    public override func sizeThatFits(_ size: CGSize) -> CGSize { inner.sizeThatFits(size) }

    /// The sheet it opens and the experiments it joins. Changing it starts the trigger over.
    @objc public var useCase: EncoreUseCase {
        get { inner.useCase == .reduceChurn ? .reduceChurn : .rewardUsers }
        set { inner.useCase = newValue.swift }
    }

    /// Why your app shows this view now, such as `[EncoreMoment streak:7]`.
    @objc public var moment: EncoreMoment? {
        didSet { inner.moment = moment?.swift }
    }

    /// Brand colours. Read when set: change the object, then set it again.
    @objc public var appearance: EncoreAppearance? {
        didSet { inner.appearance = appearance?.swift }
    }

    /// The icon the look draws in its gift spot. Changing it starts the trigger over.
    @objc public var icon: EncoreTriggerIcon = .gift {
        didSet { inner.icon = icon.swift }
    }

    /// Where the look sits when this view is wider than the look.
    @objc public var alignment: EncoreTriggerAlignment = .center {
        didSet { inner.alignment = alignment.swift }
    }

    /// Your values for the look to show, such as `@{@"minutes": @"60"}`. They never leave the device.
    @objc public var values: [String: String] {
        get { inner.values }
        set { inner.values = newValue }
    }

    /// Your headline, subheadline and button label over the look's own. They style only this view.
    @objc public var headline: String? {
        get { inner.headline }
        set { inner.headline = newValue }
    }
    @objc public var subheadline: String? {
        get { inner.subheadline }
        set { inner.subheadline = newValue }
    }
    @objc public var cta: String? {
        get { inner.cta }
        set { inner.cta = newValue }
    }

    /// The headline and subheadline of the sheet a tap opens.
    @objc public var sheetHeadline: String? {
        get { inner.sheetHeadline }
        set { inner.sheetHeadline = newValue }
    }
    @objc public var sheetSubheadline: String? {
        get { inner.sheetSubheadline }
        set { inner.sheetSubheadline = newValue }
    }

    /// Called on the main thread once per sheet this view opens, after it closes, with the
    /// values `showWithCompletion:` delivers. Unlock only on `EncorePresentationKindGranted`.
    @objc public var onResult: ((EncorePresentationResult, NSError?) -> Void)? {
        didSet {
            guard let handler = onResult else { inner.onResult = nil; return }
            let unlockMode = self.unlockMode
            inner.onResult = { result in
                onMain {
                    let wrapped = EncorePresentationResult(result, unlockMode: unlockMode())
                    handler(wrapped, wrapped.error)
                }
            }
        }
    }
}

/// EncoreKit's `GiftsButtonView`: a gifts button whose look Encore serves per placement.
@MainActor
@objc(EncoreGiftsButtonView)
public final class EncoreGiftsButtonView: EncoreTriggerHostView {
    private var giftsButton: GiftsButtonView { inner as! GiftsButtonView }

    /// A gifts button for the reward users use case.
    @objc public convenience init(placement: String) {
        self.init(placement: placement, useCase: .rewardUsers)
    }

    /// The reduce churn use case draws nothing for now.
    @objc public init(placement: String, useCase: EncoreUseCase) {
        super.init(inner: GiftsButtonView(placement: placement, useCase: useCase.swift))
    }

    /// `EncoreAutoOpenOff` forbids a look that opens the sheet by itself. Changing it starts the trigger over.
    @objc public var autoOpen: EncoreAutoOpen {
        get { inner.autoOpen == .off ? .off : .unspecified }
        set { inner.autoOpen = newValue.swift }
    }

    /// Your app's state for this gift: locked with progress, ready, or done. Nil lets the look decide.
    @objc public var hostState: EncoreGiftsButtonState? {
        didSet { giftsButton.hostState = hostState?.swift }
    }

    /// Called on the main thread with YES when the button starts showing and NO when it stops.
    @objc public var onShowingChange: ((Bool) -> Void)? {
        didSet { giftsButton.onShowingChange = onShowingChange }
    }
}

/// EncoreKit's `ClaimReminderView`: a banner for the user's open claim, with a look Encore serves.
@MainActor
@objc(EncoreClaimReminderView)
public final class EncoreClaimReminderView: EncoreTriggerHostView {
    /// A claim reminder for the reward users use case.
    @objc public convenience init(placement: String) {
        self.init(placement: placement, useCase: .rewardUsers)
    }

    /// The reduce churn use case draws nothing for now.
    @objc public init(placement: String, useCase: EncoreUseCase) {
        super.init(inner: ClaimReminderView(placement: placement, useCase: useCase.swift))
    }
}
