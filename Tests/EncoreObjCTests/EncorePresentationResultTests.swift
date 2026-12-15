import XCTest
import Encore
@testable import EncoreObjC

/// EncoreKit has a deprecated `EncorePresentationResult` typealias; name the bridge class explicitly.
private typealias BridgeResult = EncoreObjC.EncorePresentationResult

final class EncorePresentationResultTests: XCTestCase {

    private let offer = ClaimedOffer(offerId: "o1", campaignId: "c1", advertiserName: "Brand", transactionId: "t1")

    private func presented(_ advertiser: AdvertiserOutcome,
                           publisher: PublisherOutcome = .notAttempted,
                           dismissal: DismissReason = .userTappedClose) -> BridgeResult {
        BridgeResult(.presented(.init(advertiser: advertiser, publisher: publisher, dismissal: dismissal)))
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

    func testDeviceClaimIsGrantedProvisional() {
        let r = presented(.claimed(offer))
        XCTAssertEqual(r.kind, .granted)
        XCTAssertEqual(r.reasonString, "provisional")
        XCTAssertFalse(r.isVerified)
        XCTAssertEqual(r.transactionId, "t1")
    }

    func testPurchaseIsGrantedEvenWhenTheClaimFailed() {
        let r = presented(.failed(.transport(.network(URLError(.cancelled)))), publisher: .purchased)
        XCTAssertEqual(r.kind, .granted)
        XCTAssertEqual(r.reasonString, "purchased")
        XCTAssertNil(r.error)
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
            let r = BridgeResult(.notPresented(swift))
            XCTAssertEqual(r.kind, kind, "\(swift)")
            XCTAssertEqual(r.reason, reason, "\(swift)")
            XCTAssertEqual(r.reasonString, string, "\(swift)")
            XCTAssertEqual(r.error != nil, kind == .error, "\(swift): NSError only for the error kind")
        }
    }
}
