import XCTest
import UIKit
import Encore
@testable import EncoreObjC

/// EncoreKit has a deprecated `EncorePresentationResult` typealias; name the bridge class explicitly.
private typealias BridgeResult = EncoreObjC.EncorePresentationResult

/// Stands in for EncoreKit's placement builder: records what the bridge hands it
/// and ends the presentation with `result`.
@MainActor
private final class FakePlacementBuilder: PlacementBuilderProtocol {
    let id: String
    let result: PresentationResult
    let offersAvailable: Bool
    private(set) var receivedUseCase: UseCase?
    private(set) var showCount = 0
    private(set) var hasOffersCount = 0

    init(id: String?, result: PresentationResult, offersAvailable: Bool = false) {
        self.id = id ?? ""
        self.result = result
        self.offersAvailable = offersAvailable
    }

    func hasOffers() async -> Bool {
        hasOffersCount += 1
        return offersAvailable
    }

    func show() async -> PresentationResult {
        showCount += 1
        return result
    }
    func show(resume: @escaping @Sendable (PresentationResult) -> Void) {
        showCount += 1
        resume(result)
    }
    private(set) var loadingCallback: (@Sendable (Bool) -> Void)?
    private(set) var copy: [String: String] = [:]
    private(set) var receivedAppearance: AppearanceConfig?
    private(set) var receivedMoment: Moment?
    private(set) var prefetchCount = 0
    let controller = UIViewController()

    func onLoadingStateChange(_ callback: @escaping @Sendable (Bool) -> Void) -> Self {
        loadingCallback = callback
        return self
    }
    func useCase(_ useCase: UseCase) -> Self {
        receivedUseCase = useCase
        return self
    }
    func headline(_ text: String) -> Self { copy["headline"] = text; return self }
    func subheadline(_ text: String) -> Self { copy["subheadline"] = text; return self }
    func cta(_ text: String) -> Self { copy["cta"] = text; return self }
    func decline(_ text: String) -> Self { copy["decline"] = text; return self }
    func badge(_ text: String) -> Self { copy["badge"] = text; return self }
    func appearance(_ config: AppearanceConfig) -> Self { receivedAppearance = config; return self }
    func moment(_ moment: Moment) -> Self { receivedMoment = moment; return self }
    func prefetch() { prefetchCount += 1 }
    func makeViewController(resume: @escaping @Sendable (PresentationResult) -> Void) async -> UIViewController? {
        let result = self.result
        Task { @MainActor in resume(result) }
        return controller
    }
}

@MainActor
final class EncorePlacementBuilderTests: XCTestCase {

    private let offer = ClaimedOffer(offerId: "o1", campaignId: "c1", advertiserName: "Brand", transactionId: "t1")
    private var fakes: [FakePlacementBuilder] = []
    private var receivedIds: [String?] = []

    /// A bridge builder whose EncoreKit builder is a fake ending in `result`.
    private func makeBuilder(id: String? = "p",
                             result: PresentationResult = .notPresented(.noOffers),
                             unlock: UnlockMode = .optimistic,
                             offersAvailable: Bool = false) -> EncorePlacementBuilder {
        EncorePlacementBuilder(
            id: id,
            makeSwiftBuilder: { [unowned self] id in
                self.receivedIds.append(id)
                let fake = FakePlacementBuilder(id: id, result: result, offersAvailable: offersAvailable)
                self.fakes.append(fake)
                return fake
            },
            unlockMode: { unlock }
        )
    }

    private func show(_ builder: EncorePlacementBuilder) -> (BridgeResult?, NSError?) {
        let exp = expectation(description: "show completes")
        var delivered: (BridgeResult?, NSError?) = (nil, nil)
        var calls = 0
        builder.show { result, error in
            XCTAssertTrue(Thread.isMainThread)
            calls += 1
            delivered = (result, error)
            exp.fulfill()
        }
        wait(for: [exp], timeout: 2)
        XCTAssertEqual(calls, 1, "show completes exactly once")
        return delivered
    }

    func testUseCaseDefaultsToNil() {
        XCTAssertNil(EncorePlacementBuilder(id: "p").currentUseCase)
    }

    func testUseCaseIsStoredAndChains() {
        let builder = EncorePlacementBuilder(id: "p")
        XCTAssertTrue(builder.useCase(.rewardUsers) === builder)
        XCTAssertEqual(builder.currentUseCase, .rewardUsers)
    }

    func testEveryUseCaseReachesEncoreKit() {
        let expected: [(EncoreUseCase, UseCase)] = [(.reduceChurn, .reduceChurn), (.rewardUsers, .rewardUsers)]
        XCTAssertEqual(expected.count, UseCase.allCases.count, "bridge every EncoreKit use case")
        for (objc, swift) in expected {
            fakes = []
            _ = show(makeBuilder().useCase(objc))
            XCTAssertEqual(fakes.count, 1)
            XCTAssertEqual(fakes.first?.receivedUseCase, swift, "\(objc.rawValue)")
            XCTAssertEqual(fakes.first?.showCount, 1)
        }
    }

    func testFireAndForgetForwardsTheUseCase() {
        makeBuilder().useCase(.rewardUsers).fireAndForget()
        XCTAssertEqual(fakes.first?.receivedUseCase, .rewardUsers)
        XCTAssertEqual(fakes.first?.showCount, 1)
    }

    func testNoUseCaseLeavesEncoreKitsDefault() {
        _ = show(makeBuilder())
        XCTAssertEqual(fakes.count, 1)
        XCTAssertNil(fakes.first?.receivedUseCase)
    }

    func testPlacementIdReachesEncoreKitAndEmptyIsNil() {
        _ = show(makeBuilder(id: "level_end"))
        _ = show(makeBuilder(id: ""))
        _ = show(makeBuilder(id: nil))
        XCTAssertEqual(receivedIds, ["level_end", nil, nil])
    }

    private func hasOffers(_ builder: EncorePlacementBuilder) -> Bool? {
        let exp = expectation(description: "hasOffers completes")
        let secondCall = expectation(description: "hasOffers completes a second time")
        secondCall.isInverted = true
        var delivered: Bool?
        var calls = 0
        builder.hasOffers { available in
            XCTAssertTrue(Thread.isMainThread)
            calls += 1
            delivered = available
            if calls == 1 { exp.fulfill() } else { secondCall.fulfill() }
        }
        wait(for: [exp], timeout: 2)
        // Inverted: fails if a late second completion arrives.
        wait(for: [secondCall], timeout: 0.5)
        return delivered
    }

    func testHasOffersForwardsTheUseCaseAndEncoreKitsAnswer() {
        for available in [true, false] {
            fakes = []
            XCTAssertEqual(hasOffers(makeBuilder(offersAvailable: available).useCase(.rewardUsers)), available)
            XCTAssertEqual(fakes.count, 1)
            XCTAssertEqual(fakes.first?.receivedUseCase, .rewardUsers)
            XCTAssertEqual(fakes.first?.hasOffersCount, 1)
            XCTAssertEqual(fakes.first?.showCount, 0, "hasOffers never presents")
        }
    }

    func testHasOffersPassesThePlacementId() {
        _ = hasOffers(makeBuilder(id: "level_end"))
        XCTAssertEqual(receivedIds, ["level_end"])
        XCTAssertNil(fakes.first?.receivedUseCase)
    }

    func testStrictShowDoesNotGrantAnUnverifiedClaim() {
        let claimed = PresentationResult.presented(.init(advertiser: .claimed(offer), publisher: .notAttempted,
                                                         dismissal: .userSwipedDown))
        let (strict, strictError) = show(makeBuilder(result: claimed, unlock: .strict))
        XCTAssertEqual(strict?.kind, .pendingVerification)
        XCTAssertEqual(strict?.reasonString, "claimed")
        XCTAssertNil(strictError)

        let (optimistic, _) = show(makeBuilder(result: claimed, unlock: .optimistic))
        XCTAssertEqual(optimistic?.kind, .granted)
        XCTAssertEqual(optimistic?.reasonString, "claimed")
    }

    func testErrorResultDeliversTheNSError() {
        let (result, error) = show(makeBuilder(result: .notPresented(.notConfigured)))
        XCTAssertEqual(result?.kind, .error)
        XCTAssertEqual(error?.domain, EncoreObjC.EncoreErrorInfo.domain)
    }

    /// Writes and reads the use case from many threads at once. CI runs the package
    /// tests under the Thread Sanitizer, which fails this test on an unsynchronized
    /// read or write. Without it the test still checks that no read sees a value
    /// that was never written (the use case is set before the concurrent phase, so
    /// nil is impossible) and that the last write wins.
    func testConcurrentUseCaseWritesAndReadsAreSafe() {
        let builder = EncorePlacementBuilder(id: "p")
        builder.useCase(.reduceChurn)
        let lock = NSLock()
        var nilReads = 0
        DispatchQueue.concurrentPerform(iterations: 10_000) { i in
            if i.isMultiple(of: 2) {
                builder.useCase(i.isMultiple(of: 4) ? .reduceChurn : .rewardUsers)
            } else if builder.currentUseCase == nil {
                lock.lock(); nilReads += 1; lock.unlock()
            }
        }
        XCTAssertEqual(nilReads, 0)
        builder.useCase(.rewardUsers)
        XCTAssertEqual(builder.currentUseCase, .rewardUsers)
        builder.useCase(.reduceChurn)
        XCTAssertEqual(builder.currentUseCase, .reduceChurn)
    }

    // MARK: - Builder parity

    func testCopyAppearanceAndMomentReachEncoreKit() {
        let appearance = EncoreAppearance()
        appearance.accentColor = "#5671FF"
        let builder = makeBuilder().useCase(.rewardUsers)
            .headline("H").subheadline("S").cta("C").decline("D").badge("B")
            .appearance(appearance).moment(.streak(7))
        _ = show(builder)
        let fake = fakes.first
        XCTAssertEqual(fake?.copy, ["headline": "H", "subheadline": "S", "cta": "C", "decline": "D", "badge": "B"])
        XCTAssertEqual(fake?.receivedAppearance?.accentColor, "#5671FF")
        XCTAssertEqual(fake?.receivedMoment, .streak(7))
    }

    func testUnsetSettersLeaveEncoreKitsDefaults() {
        _ = show(makeBuilder())
        XCTAssertEqual(fakes.first?.copy, [:])
        XCTAssertNil(fakes.first?.receivedAppearance)
        XCTAssertNil(fakes.first?.receivedMoment)
        XCTAssertNil(fakes.first?.loadingCallback)
    }

    func testLastSetterCallWins() {
        _ = show(makeBuilder().headline("first").headline("second"))
        XCTAssertEqual(fakes.first?.copy["headline"], "second")
    }

    func testLocationAndTriggerAreRecorded() {
        let builder = EncorePlacementBuilder(id: "p").location(.inFlow).trigger(.standalone)
        XCTAssertEqual(builder.currentSettings.location, .inFlow)
        XCTAssertEqual(builder.currentSettings.trigger, .standalone)
    }

    func testEveryLocationAndTriggerStyleMaps() {
        let locations: [(EncorePlacementLocation, PlacementLocation)] = [
            (.home, .home), (.settings, .settings), (.results, .results), (.inFlow, .inFlow),
            (.notification, .notification), (.email, .email), (.custom, .custom),
        ]
        XCTAssertEqual(locations.count, PlacementLocation.allCases.count, "bridge every PlacementLocation")
        for (objc, swift) in locations { XCTAssertEqual(objc.swift, swift, "\(objc.rawValue)") }
        XCTAssertEqual(TriggerStyle.allCases.count, 2, "bridge every TriggerStyle")
        XCTAssertEqual(EncoreTriggerStyle.embedded.swift, .embedded)
        XCTAssertEqual(EncoreTriggerStyle.standalone.swift, .standalone)
    }

    func testLoadingStateReachesTheHandlerOnMain() {
        let exp = expectation(description: "loading handler")
        exp.expectedFulfillmentCount = 2
        var states: [Bool] = []
        _ = show(makeBuilder().onLoadingStateChange { loading in
            XCTAssertTrue(Thread.isMainThread)
            states.append(loading)
            exp.fulfill()
        })
        let callback = fakes.first?.loadingCallback
        DispatchQueue.global().async { callback?(true); callback?(false) }
        wait(for: [exp], timeout: 2)
        XCTAssertEqual(states, [true, false])
    }

    func testPrefetchForwardsTheSettings() {
        makeBuilder(id: "level_end").useCase(.rewardUsers).prefetch()
        XCTAssertEqual(receivedIds, ["level_end"])
        XCTAssertEqual(fakes.first?.receivedUseCase, .rewardUsers)
        XCTAssertEqual(fakes.first?.prefetchCount, 1)
        XCTAssertEqual(fakes.first?.showCount, 0)
    }

    func testMakeViewControllerDeliversTheControllerThenTheResult() {
        let gotController = expectation(description: "controller")
        let gotResult = expectation(description: "result")
        var order: [String] = []
        var controller: UIViewController?
        makeBuilder(result: .notPresented(.noOffers)).makeViewController(result: { result, error in
            XCTAssertTrue(Thread.isMainThread)
            XCTAssertEqual(result?.kind, .notGranted)
            XCTAssertNil(error)
            order.append("result")
            gotResult.fulfill()
        }, completion: { vc in
            XCTAssertTrue(Thread.isMainThread)
            controller = vc
            order.append("controller")
            gotController.fulfill()
        })
        wait(for: [gotController, gotResult], timeout: 2)
        XCTAssertTrue(controller === fakes.first?.controller)
        XCTAssertEqual(order, ["controller", "result"])
        XCTAssertEqual(fakes.first?.showCount, 0)
    }
}
