import UIKit
import Combine
import Encore

/// The open claim a reminder shows. Wraps `EncoreClaim.Reminder`.
@objc(EncoreClaimReminderInfo)
public final class EncoreClaimReminderInfo: NSObject {
    @objc public let advertiserName: String
    @objc public let logoURL: URL?
    /// The claimed offer's perk as the sheet showed it.
    @objc public let perk: String?
    @objc public let claimedAt: Date
    /// When the reminder ends: 24 hours after the claim.
    @objc public let deadline: Date
    /// Open claims, this one included.
    @objc public let claimCount: Int
    @objc public let transactionId: String

    internal init(_ swift: EncoreClaim.Reminder) {
        advertiserName = swift.advertiserName
        logoURL = swift.logoURL
        perk = swift.perk
        claimedAt = swift.claimedAt
        deadline = swift.deadline
        claimCount = swift.claimCount
        transactionId = swift.transactionId
        super.init()
    }
}

/// What `presentWithCompletion:` did. Wraps `PresentOutcome`.
@objc(EncorePresentOutcome)
public final class EncorePresentOutcome: NSObject {
    /// Whether the look is on screen.
    @objc public let shown: Bool
    /// How it showed, or `EncorePresentedModeNone` when nothing showed or the mode is newer than this bridge.
    @objc public let mode: EncorePresentedMode
    /// Why nothing showed, such as `"noLook"` or `"placementDay"` (the names every platform uses),
    /// `"unknown"` for an outcome newer than this bridge, or nil when shown.
    @objc public let suppressedReason: String?

    internal init(_ swift: PresentOutcome) {
        switch swift {
        case let .shown(mode):
            shown = true
            self.mode = EncorePresentedMode(mode)
            suppressedReason = nil
        case let .suppressed(reason):
            shown = false
            mode = .none
            suppressedReason = reason.rawValue
        @unknown default:
            shown = false
            mode = .none
            suppressedReason = "unknown"
        }
        super.init()
    }
}

/// Returned by `-[EncoreClaimHandle bindView:handlesTap:]`. Call `unbind` to undo the binding.
@objc(EncoreClaimBinding)
public final class EncoreClaimBinding: NSObject {
    private var undo: (() -> Void)?

    internal init(_ undo: @escaping () -> Void) {
        self.undo = undo
        super.init()
    }

    /// Removes the measurement and the tap handling. Later calls do nothing.
    @MainActor @objc public func unbind() {
        undo?()
        undo = nil
    }
}

/// The Obj-C face of EncoreKit's `EncoreClaim`: for your own gifts button or claim reminder when
/// `EncoreGiftsButtonView` and `EncoreClaimReminderView` do not fit your design. Read the state, draw
/// it, and bind your view. Main thread only. Keep a strong reference while your view is on screen.
@MainActor
@objc(EncoreClaimHandle)
public final class EncoreClaimHandle: NSObject {
    internal let claim: EncoreClaim
    private let unlockMode: @MainActor () -> UnlockMode
    private var stateCancellable: AnyCancellable?
    /// Bumped on every `onStateChange` set, so a call queued for an older handler is dropped.
    private var stateGeneration = 0

    internal init(claim: EncoreClaim,
                  unlockMode: @escaping @MainActor () -> UnlockMode = { EncoreClient.shared.configuredUnlockMode }) {
        self.claim = claim
        self.unlockMode = unlockMode
        super.init()
    }

    /// A handle for the reward users use case.
    @objc(claimWithPlacement:)
    public static func claim(placement: String) -> EncoreClaimHandle {
        claim(placement: placement, useCase: .rewardUsers, autoOpen: .unspecified)
    }

    /// The reduce churn use case stays hidden for now. `EncoreAutoOpenOff` forbids opening the sheet by itself.
    @objc(claimWithPlacement:useCase:autoOpen:)
    public static func claim(placement: String, useCase: EncoreUseCase, autoOpen: EncoreAutoOpen) -> EncoreClaimHandle {
        EncoreClaimHandle(claim: Encore.claim(placement: placement, useCase: useCase.swift, autoOpen: autoOpen.swift))
    }

    // MARK: - State

    /// What to draw now.
    @objc public var stateKind: EncoreClaimStateKind {
        switch claim.state {
        case .hidden: return .hidden
        case .gifts: return .gifts
        case .reminder: return .reminder
        case .thanks: return .thanks
        @unknown default: return .hidden
        }
    }

    /// Whether to show your entry point: YES only when the last check found offers for this user.
    @objc public var hasOffers: Bool { claim.hasOffers }

    /// The sheet's offer count for gifts and thanks, else 0.
    @objc public var offerCount: Int {
        switch claim.state {
        case let .gifts(g), let .thanks(g): return g.offerCount
        default: return 0
        }
    }

    /// Up to eight brand logos for gifts and thanks, in the sheet's order, else empty.
    @objc public var logoURLs: [URL] {
        switch claim.state {
        case let .gifts(g), let .thanks(g): return g.logoURLs
        default: return []
        }
    }

    /// The open claim for a reminder, else nil.
    @objc public var reminder: EncoreClaimReminderInfo? {
        if case let .reminder(r) = claim.state { return EncoreClaimReminderInfo(r) }
        return nil
    }

    /// Called on the main thread with the handle each time its state changes, and once right
    /// after you set it, with the current state. Redraw your view from the handle there. Nil stops it.
    @objc public var onStateChange: ((EncoreClaimHandle) -> Void)? {
        didSet {
            stateCancellable = nil
            stateGeneration += 1
            guard let handler = onStateChange else { return }
            let generation = stateGeneration
            stateCancellable = claim.$state.removeDuplicates().sink { [weak self] _ in
                // @Published sends before the property changes, so read the handle on the next turn.
                DispatchQueue.main.async {
                    guard let self, self.stateGeneration == generation else { return }
                    handler(self)
                }
            }
        }
    }

    // MARK: - Settings

    /// Why your app shows the claim now, such as `[EncoreMoment streak:7]`.
    @objc public var moment: EncoreMoment? {
        didSet { claim.moment(moment?.swift) }
    }

    /// The headline and subheadline of every sheet a tap opens.
    @objc public var sheetHeadline: String? {
        get { claim.sheetHeadline }
        set { claim.sheetHeadline = newValue }
    }
    @objc public var sheetSubheadline: String? {
        get { claim.sheetSubheadline }
        set { claim.sheetSubheadline = newValue }
    }

    /// Called on the main thread once per sheet a tap opens, after it closes, with the values
    /// `showWithCompletion:` delivers. Unlock only on `EncorePresentationKindGranted`.
    @objc public var onResult: ((EncorePresentationResult, NSError?) -> Void)? {
        didSet {
            guard let handler = onResult else { claim.onResult = nil; return }
            let unlockMode = self.unlockMode
            claim.onResult = { result in
                onMain {
                    let wrapped = EncorePresentationResult(result, unlockMode: unlockMode())
                    handler(wrapped, wrapped.error)
                }
            }
        }
    }

    // MARK: - Actions

    /// Measures `view` for impressions and, with `handlesTap`, opens the sheet on a tap.
    /// Keep the returned binding and call `unbind` when the view goes away.
    @objc(bindView:handlesTap:)
    public func bind(_ view: UIView, handlesTap: Bool) -> EncoreClaimBinding {
        EncoreClaimBinding(claim.bind(view, handlesTap: handlesTap))
    }

    /// How much of your view is on screen, 0 to 1. `bindView:handlesTap:` reports it for you.
    @objc(setVisible:)
    public func setVisible(_ fraction: Double) { claim.setVisible(fraction) }

    /// Opens the reward sheet from your own tap handler and calls `completion` on the main thread
    /// once it closes. While the state is hidden it completes at once with `no_offer_available`.
    @objc(tapWithTarget:completion:)
    public func tap(target: EncoreClaimTarget, completion: ((EncorePresentationResult, NSError?) -> Void)?) {
        Task {
            let result = await claim.tap(target: target.swift)
            let wrapped = EncorePresentationResult(result, unlockMode: unlockMode())
            completion?(wrapped, wrapped.error)
        }
    }

    /// Hides the reminder on this device. Does nothing unless the state is a reminder.
    @objc public func dismiss() { claim.dismiss() }

    /// Shows Encore's look for this placement over the screen, if Encore serves one, and calls
    /// `completion` on the main thread once it is on screen, or with why nothing showed.
    @objc(presentWithCompletion:)
    public func present(completion: ((EncorePresentOutcome) -> Void)?) {
        Task {
            let outcome = await claim.present()
            completion?(EncorePresentOutcome(outcome))
        }
    }
}
