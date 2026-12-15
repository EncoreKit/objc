import Foundation
import Encore

/// The result of `-[EncorePlacementBuilder showWithCompletion:]`, reduced to
/// granted / notGranted / error plus a reason.
@objc(EncorePresentationResult)
public final class EncorePresentationResult: NSObject {
    @objc public let kind: EncorePresentationKind

    /// Why the presentation ended. `EncoreNotGrantedReasonNone` when granted.
    @objc public let reason: EncoreNotGrantedReason

    /// A short, stable string for logs and analytics, using EncoreKit's wire values.
    /// Granted: `"verified"` (the server confirmed the claim while the sheet was open),
    /// `"provisional"` (claimed on the device; server confirmation may come later), or
    /// `"purchased"`. Not granted: e.g. `"no_offer_available"`, `"unsupported_ios"`,
    /// `"close_button"`. Error: the error type, e.g. `"network_error"`; the completion's
    /// `NSError` has the message.
    ///
    /// With `EncoreUnlockModeStrict`, do not unlock on `"provisional"`: the server has
    /// not confirmed that claim yet. To learn when it does, check
    /// `-[EncoreClient isActive:scope:completion:]` with `EncoreEntitlementScopeVerified`.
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

    /// Always nil with EncoreKit 2.x: the presentation result no longer carries
    /// an entitlement. Check one with `-[EncoreClient isActive:scope:completion:]`.
    @available(*, deprecated, message: "Always nil with EncoreKit 2.x. Use -[EncoreClient isActive:scope:completion:].")
    @objc public let entitlement: EncoreEntitlement? = nil

    /// The failure, when `kind` is error.
    internal let error: NSError?

    internal init(_ swift: PresentationResult) {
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
            case .claimed(let offer):
                kind = .granted; reason = .none; reasonString = "provisional"
                claim = offer
            case _ where outcome.publisher == .purchased:
                // The user bought through the sheet: that stands even when an offer claim failed.
                kind = .granted; reason = .none; reasonString = "purchased"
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
