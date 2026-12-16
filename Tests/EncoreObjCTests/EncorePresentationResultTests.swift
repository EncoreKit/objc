import XCTest
import Encore
@testable import EncoreObjC

/// EncoreKit has a deprecated `EncorePresentationResult` typealias; name the bridge class explicitly.
private typealias BridgeResult = EncoreObjC.EncorePresentationResult

final class EncorePresentationResultTests: XCTestCase {

    private let offer = ClaimedOffer(offerId: "o1", campaignId: "c1", advertiserName: "Brand", transactionId: "t1")

    private func presented(_ advertiser: AdvertiserOutcome,
                           publisher: PublisherOutcome = .notAttempted,
                           dismissal: DismissReason = .userTappedClose,
                           unlock: UnlockMode = .optimistic) -> BridgeResult {
        BridgeResult(.presented(.init(advertiser: advertiser, publisher: publisher, dismissal: dismissal)),
                     unlockMode: unlock)
    }

    func testVerifiedClaimIsGrantedAndVerified() {
        let r = presented(.verified(offer))
        XCTAssertEqual(r.kind, .granted)
        XCTAssertEqual(r.reason, .none)
        XCTAssertEqual(r.reasonString, "verified")
        XCTAssertTrue(r.isVerified)
        XCTAssertEqual(r.offerId, "o1")
        XCTAssertEqual(r.campaignId, "c1")
        XCTAssertEqual(r.advertiserName, "Brand")
        XCTAssertEqual(r.transactionId, "t1")
        XCTAssertNil(r.error)
    }

    func testVerifiedClaimIsGrantedInStrictMode() {
        let r = presented(.verified(offer), unlock: .strict)
        XCTAssertEqual(r.kind, .granted)
        XCTAssertEqual(r.reasonString, "verified")
        XCTAssertTrue(r.isVerified)
    }

    func testOptimisticDeviceClaimIsGranted() {
        let r = presented(.claimed(offer), unlock: .optimistic)
        XCTAssertEqual(r.kind, .granted)
        XCTAssertEqual(r.reason, .none)
        XCTAssertEqual(r.reasonString, "claimed")
        XCTAssertFalse(r.isVerified)
        XCTAssertEqual(r.transactionId, "t1")
        XCTAssertNil(r.error)
    }

    /// Strict mode: a claim the server has not confirmed (for example the user closed the
    /// sheet while verification was still polling) must not come back as granted.
    func testStrictDeviceClaimIsPendingVerificationNotGranted() {
        for dismissal in [DismissReason.userSwipedDown, .userTappedClose, .flowCompleted] {
            let r = presented(.claimed(offer), dismissal: dismissal, unlock: .strict)
            XCTAssertEqual(r.kind, .pendingVerification, "\(dismissal)")
            XCTAssertNotEqual(r.kind, .granted, "\(dismissal)")
            XCTAssertEqual(r.reason, .none, "\(dismissal)")
            XCTAssertEqual(r.reasonString, "claimed", "\(dismissal)")
            XCTAssertFalse(r.isVerified, "\(dismissal)")
            XCTAssertEqual(r.offerId, "o1", "\(dismissal)")
            XCTAssertEqual(r.campaignId, "c1", "\(dismissal)")
            XCTAssertEqual(r.transactionId, "t1", "\(dismissal): keep it to match the later verification")
            XCTAssertNil(r.error, "\(dismissal)")
        }
    }

    func testStrictPurchaseIsGrantedEvenWithAnUnverifiedClaim() {
        let r = presented(.claimed(offer), publisher: .purchased, unlock: .strict)
        XCTAssertEqual(r.kind, .granted)
        XCTAssertEqual(r.reasonString, "purchased")
        XCTAssertFalse(r.isVerified)
        XCTAssertEqual(r.offerId, "o1")
    }

    func testOptimisticClaimOutranksAPurchase() {
        let r = presented(.claimed(offer), publisher: .purchased, unlock: .optimistic)
        XCTAssertEqual(r.kind, .granted)
        XCTAssertEqual(r.reasonString, "claimed")
    }

    func testPurchaseIsGrantedEvenWhenTheClaimFailed() {
        for unlock in [UnlockMode.optimistic, .strict] {
            let r = presented(.failed(.transport(.network(URLError(.cancelled)))), publisher: .purchased, unlock: unlock)
            XCTAssertEqual(r.kind, .granted, "\(unlock)")
            XCTAssertEqual(r.reasonString, "purchased", "\(unlock)")
            XCTAssertNil(r.error, "\(unlock)")
        }
    }

    func testFailedClaimIsAnErrorWithTheEncoreError() {
        let r = presented(.failed(.protocol(.api(status: 500, code: "x", message: "boom"))))
        XCTAssertEqual(r.kind, .error)
        XCTAssertEqual(r.reason, .error)
        XCTAssertEqual(r.reasonString, "api_error")
        XCTAssertEqual(r.error?.domain, EncoreObjC.EncoreErrorInfo.domain)
        XCTAssertEqual(r.error?.code, EncoreErrorCode.protocolAPI.rawValue)
        XCTAssertNil(r.campaignId)
    }

    func testClosedWithoutClaimIsNotGrantedWithTheDismissal() {
        let r = presented(.notAttempted, dismissal: .userSwipedDown)
        XCTAssertEqual(r.kind, .notGranted)
        XCTAssertEqual(r.reason, .userSwipedDown)
        XCTAssertEqual(r.reasonString, "swipe_dismiss")
        XCTAssertNil(r.error)
    }

    /// Pins every EncoreKit dismissal. A new `DismissReason` in a later EncoreKit fails
    /// the count check until it is given a mapping here.
    func testEveryDismissReasonMapsToANotGrantedReasonAndItsWireValue() {
        let expected: [DismissReason: EncoreNotGrantedReason] = [
            .userTappedClose:   .userTappedClose,
            .userSwipedDown:    .userSwipedDown,
            .userCancelled:     .userCancelled,
            .lastOfferDeclined: .lastOfferDeclined,
            .dismissed:         .dismissed,
            .cooldown:          .cooldown,
            .flowCompleted:     .flowCompleted,
            .interrupted:       .interrupted,
            .offerClaimed:      .dismissed,
            .appBackgrounded:   .dismissed,
            .appTerminated:     .dismissed,
        ]
        XCTAssertEqual(expected.count, DismissReason.allCases.count, "map every DismissReason")
        for dismissal in DismissReason.allCases {
            for unlock in [UnlockMode.optimistic, .strict] {
                let r = presented(.notAttempted, dismissal: dismissal, unlock: unlock)
                XCTAssertEqual(r.kind, .notGranted, "\(dismissal)")
                XCTAssertEqual(r.reason, expected[dismissal], "\(dismissal)")
                XCTAssertEqual(r.reasonString, dismissal.rawValue, "\(dismissal)")
                XCTAssertNil(r.error, "\(dismissal)")
            }
        }
    }

    func testNotPresentedReasonsUseEncoreKitWireValues() {
        let cases: [(NotPresentedReason, EncorePresentationKind, EncoreNotGrantedReason, String)] = [
            (.noOffers,           .notGranted, .noOffersAvailable,  "no_offer_available"),
            (.unsupportedOS,      .notGranted, .unsupportedOS,      "unsupported_ios"),
            (.alreadyPresenting,  .notGranted, .alreadyPresenting,  "already_presenting"),
            (.experimentControl,  .notGranted, .experimentControl,  "experiment_control"),
            (.useCaseUnavailable, .notGranted, .useCaseUnavailable, "use_case_unavailable"),
            (.disabled,           .notGranted, .disabled,           "disabled"),
            (.notConfigured,      .error,      .notConfigured,      "not_configured"),
            (.error(.transport(.network(URLError(.notConnectedToInternet)))), .error, .error, "network_error"),
        ]
        for (swift, kind, reason, string) in cases {
            let r = BridgeResult(.notPresented(swift), unlockMode: .strict)
            XCTAssertEqual(r.kind, kind, "\(swift)")
            XCTAssertEqual(r.reason, reason, "\(swift)")
            XCTAssertEqual(r.reasonString, string, "\(swift)")
            XCTAssertEqual(r.error != nil, kind == .error, "\(swift): NSError only for the error kind")
        }
    }
}
