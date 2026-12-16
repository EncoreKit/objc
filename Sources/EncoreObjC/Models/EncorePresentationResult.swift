import Foundation
import Encore

/// The result of `-[EncorePlacementBuilder showWithCompletion:]`, reduced to
/// granted / notGranted / pendingVerification / error plus a reason.
///
/// Only `EncorePresentationKindGranted` means unlock. With `EncoreUnlockModeStrict`
/// a claim the server has not confirmed yet comes back as
/// `EncorePresentationKindPendingVerification`, never as granted.
@objc(EncorePresentationResult)
public final class EncorePresentationResult: NSObject {
    @objc public let kind: EncorePresentationKind

    /// Why the presentation ended. `EncoreNotGrantedReasonNone` when granted or
    /// pending verification.
    @objc public let reason: EncoreNotGrantedReason

    /// A short, stable string for logs and analytics.
    ///
    /// - Granted: `"verified"` (the server confirmed the claim while the sheet was open),
    ///   `"claimed"` (optimistic mode only: claimed on the device, server confirmation may
    ///   come later), or `"purchased"` (the user bought through the sheet).
    /// - Pending verification (strict mode only): `"claimed"`.
    /// - Not granted: the `DismissReason` or `NotPresentedReason` wire value, e.g.
    ///   `"close_button"`, `"no_offer_available"`, `"unsupported_ios"`.
    /// - Error: the error type, e.g. `"network_error"`; the completion's `NSError` has the message.
    ///
    /// `"verified"` and `"claimed"` are the advertiser stage names the React Native and
    /// Flutter bridges report (`advertiser.type`); `"purchased"` is their publisher outcome.
    @objc public let reasonString: String

    /// Whether the server confirmed the claim. Only ever YES when `kind` is granted.
    @objc public let isVerified: Bool

    /// The claimed offer's campaign id, when an offer was claimed.
    @objc public let campaignId: String?

    /// The claimed offer's advertiser name, when an offer was claimed.
    @objc public let advertiserName: String?

    /// The claimed offer's id, when an offer was claimed.
    @objc public let offerId: String?

    /// The claim's transaction id, when the claim has one. Keep it: it carries the attribution.
    @objc public let transactionId: String?

    /// Removed: EncoreKit 2.x results carry no entitlement, and reading it from
    /// Obj-C gave 0 (`EncoreEntitlementKindFreeTrial`) on every grant. Check one with
    /// `-[EncoreClient isActive:scope:completion:]`.
    @available(*, unavailable, message: "EncoreKit 2.x results carry no entitlement. Use -[EncoreClient isActive:scope:completion:].")
    @objc public var entitlement: EncoreEntitlement? { nil }

    /// The failure, when `kind` is error.
    internal let error: NSError?

    /// - Parameter unlockMode: the mode EncoreKit was configured with. Under strict,
    ///   an advertiser claim the server has not verified is pending, not granted.
    internal init(_ swift: PresentationResult, unlockMode: UnlockMode) {
        var claim: ClaimedOffer?
        var verified = false
        var error: NSError?
        switch swift {
        case .notPresented(let notPresented):
            reason = EncoreNotGrantedReason(notPresented)
            switch notPresented {
            case .error(let e):
                kind = .error
                error = e.asNSError
                reasonString = e.bridgeIdentifier
            case .notConfigured:
                kind = .error
                error = EncoreError.integration(.notConfigured).asNSError
                reasonString = "not_configured"
            case .alreadyPresenting:  kind = .notGranted; reasonString = "already_presenting"
            case .unsupportedOS:      kind = .notGranted; reasonString = "unsupported_ios"
            case .noOffers:           kind = .notGranted; reasonString = "no_offer_available"
            case .experimentControl:  kind = .notGranted; reasonString = "experiment_control"
            case .useCaseUnavailable: kind = .notGranted; reasonString = "use_case_unavailable"
            case .disabled:           kind = .notGranted; reasonString = "disabled"
            @unknown default:         kind = .notGranted; reasonString = "not_presented"
            }
        case .presented(let outcome):
            switch outcome.advertiser {
            case .verified(let offer):
                kind = .granted; reason = .none; reasonString = "verified"
                claim = offer; verified = true
            case .claimed(let offer) where unlockMode != .strict:
                kind = .granted; reason = .none; reasonString = "claimed"
                claim = offer
            case _ where outcome.publisher == .purchased:
                // The user bought through the sheet: that stands even when an offer
                // claim failed or (strict) is not verified yet.
                kind = .granted; reason = .none; reasonString = "purchased"
                if case .claimed(let offer) = outcome.advertiser { claim = offer }
            case .claimed(let offer):
                // Strict: the server has not confirmed this claim (e.g. the sheet was
                // closed while verification polled). Not a grant.
                kind = .pendingVerification; reason = .none; reasonString = "claimed"
                claim = offer
            case .failed(let e):
                kind = .error; reason = .error; reasonString = e.bridgeIdentifier
                error = e.asNSError
            default:
                kind = .notGranted
                reason = EncoreNotGrantedReason(outcome.dismissal)
                reasonString = outcome.dismissal.rawValue
            }
        @unknown default:
            kind = .notGranted; reason = .dismissed; reasonString = "not_presented"
        }
        self.isVerified = verified
        self.campaignId = claim?.campaignId
        self.advertiserName = claim?.advertiserName
        self.offerId = claim?.offerId
        self.transactionId = claim?.transactionId
        self.error = error
        super.init()
    }
}
