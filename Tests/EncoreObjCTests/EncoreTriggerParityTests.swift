import XCTest
import UIKit
import Encore
@testable import EncoreObjC

private typealias BridgeResult = EncoreObjC.EncorePresentationResult

@MainActor
final class EncoreTriggerParityTests: XCTestCase {

    // MARK: - Trigger views

    func testTriggerViewForwardsEverySetting() {
        let view = EncoreGiftsButtonView(placement: "streak")
        let inner = view.inner
        XCTAssertTrue(inner is GiftsButtonView)
        XCTAssertTrue(inner.superview === view)
        XCTAssertEqual(inner.useCase, .rewardUsers)

        let look = EncoreAppearance()
        look.accentColor = "#5671FF"
        view.moment = .streak(7)
        view.appearance = look
        view.autoOpen = .off
        view.icon = .appIcon
        view.alignment = .leading
        view.values = ["minutes": "60"]
        view.headline = "H"; view.subheadline = "S"; view.cta = "C"
        view.sheetHeadline = "SH"; view.sheetSubheadline = "SS"
        view.useCase = .reduceChurn

        XCTAssertEqual(inner.moment, .streak(7))
        XCTAssertEqual(inner.appearance?.accentColor, "#5671FF")
        XCTAssertEqual(inner.autoOpen, .off)
        XCTAssertEqual(inner.icon, .appIcon)
        XCTAssertEqual(inner.alignment, .leading)
        XCTAssertEqual(inner.values, ["minutes": "60"])
        XCTAssertEqual([inner.headline, inner.subheadline, inner.cta], ["H", "S", "C"])
        XCTAssertEqual([inner.sheetHeadline, inner.sheetSubheadline], ["SH", "SS"])
        XCTAssertEqual(inner.useCase, .reduceChurn)
        XCTAssertEqual(view.useCase, .reduceChurn)

        view.autoOpen = .unspecified
        view.moment = nil
        XCTAssertNil(inner.autoOpen)
        XCTAssertNil(inner.moment)
    }

    func testHostViewTakesItsSizeFromTheEdgePinsOnly() {
        // A forwarded intrinsic size goes stale when the look hides; the pins follow it.
        let view = EncoreGiftsButtonView(placement: "streak")
        XCTAssertEqual(view.intrinsicContentSize, CGSize(width: UIView.noIntrinsicMetric, height: UIView.noIntrinsicMetric))
        XCTAssertEqual(view.constraints.filter { $0.firstItem === view.inner || $0.secondItem === view.inner }.count, 4)
    }

    func testGenericTriggerWrapsEncoreKitsTriggerView() {
        let view = EncoreTriggerHostView(triggerId: "giftsButton", placement: "milestone_reached", useCase: .reduceChurn)
        XCTAssertTrue(type(of: view.inner) == EncoreTriggerView.self)
        XCTAssertEqual(view.inner.useCase, .reduceChurn)
        XCTAssertEqual(EncoreTriggerHostView(triggerId: "claimReminder", placement: "home").inner.useCase, .rewardUsers)
    }

    func testClaimReminderViewWrapsEncoreKitsView() {
        let view = EncoreClaimReminderView(placement: "home", useCase: .rewardUsers)
        XCTAssertTrue(view.inner is ClaimReminderView)
    }

    func testGiftsButtonHostStateAndShowingChangeReachEncoreKit() {
        let view = EncoreGiftsButtonView(placement: "streak")
        let button = view.inner as! GiftsButtonView
        view.hostState = .locked(completed: 3, of: 7)
        XCTAssertEqual(button.hostState, .locked(completed: 3, of: 7))
        view.hostState = .ready
        XCTAssertEqual(button.hostState, .ready)
        view.hostState = nil
        XCTAssertNil(button.hostState)

        var showing: [Bool] = []
        view.onShowingChange = { showing.append($0) }
        button.onShowingChange?(true)
        XCTAssertEqual(showing, [true])
    }

    func testTriggerOnResultDeliversTheWrappedResultOnMain() {
        let view = EncoreGiftsButtonView(placement: "streak")
        let exp = expectation(description: "onResult")
        view.onResult = { result, error in
            XCTAssertTrue(Thread.isMainThread)
            XCTAssertEqual(result.kind, .notGranted)
            XCTAssertEqual(result.reasonString, "no_offer_available")
            XCTAssertNil(error)
            exp.fulfill()
        }
        let callback = view.inner.onResult
        DispatchQueue.global().async { callback?(.notPresented(.noOffers)) }
        wait(for: [exp], timeout: 2)
        view.onResult = nil
        XCTAssertNil(view.inner.onResult)
    }

    func testGiftsButtonStateFactoriesMap() {
        XCTAssertEqual(EncoreGiftsButtonState.locked(progress: 0.5).swift, .locked(progress: 0.5))
        XCTAssertEqual(EncoreGiftsButtonState.locked(progress: nil).swift, .locked(progress: nil))
        XCTAssertEqual(EncoreGiftsButtonState.locked(completed: 2, of: 5).swift, .locked(completed: 2, of: 5))
        XCTAssertEqual(EncoreGiftsButtonState.ready.swift, .ready)
        XCTAssertEqual(EncoreGiftsButtonState.done.swift, .done)
    }

    func testEveryTriggerEnumMaps() {
        let alignments: [(EncoreTriggerAlignment, EncoreAlignment)] = [(.center, .center), (.leading, .leading), (.trailing, .trailing)]
        XCTAssertEqual(alignments.count, EncoreAlignment.allCases.count)
        for (objc, swift) in alignments { XCTAssertEqual(objc.swift, swift, "\(objc.rawValue)") }
        let icons: [(EncoreTriggerIcon, TriggerIcon)] = [(.gift, .gift), (.appIcon, .appIcon), (.none, .none)]
        XCTAssertEqual(icons.count, TriggerIcon.allCases.count)
        for (objc, swift) in icons { XCTAssertEqual(objc.swift, swift, "\(objc.rawValue)") }
        let targets: [(EncoreClaimTarget, EncoreClaim.Target)] = [(.button, .button), (.card, .card), (.arrow, .arrow)]
        XCTAssertEqual(targets.count, EncoreClaim.Target.allCases.count)
        for (objc, swift) in targets { XCTAssertEqual(objc.swift, swift, "\(objc.rawValue)") }
        XCTAssertEqual(AutoOpen.allCases, [.off])
        XCTAssertEqual(EncoreAutoOpen.off.swift, .off)
        XCTAssertNil(EncoreAutoOpen.unspecified.swift)
        let modes: [(PresentedMode, EncorePresentedMode)] = [(.popup, .popup), (.halfSheet, .halfSheet), (.fullScreen, .fullScreen)]
        XCTAssertEqual(modes.count, PresentedMode.allCases.count)
        for (swift, objc) in modes { XCTAssertEqual(EncorePresentedMode(swift), objc, swift.rawValue) }
    }

    // MARK: - Present outcome

    func testPresentOutcomeMapsShownAndSuppressed() {
        let shown = EncorePresentOutcome(.shown(.halfSheet))
        XCTAssertTrue(shown.shown)
        XCTAssertEqual(shown.mode, .halfSheet)
        XCTAssertNil(shown.suppressedReason)

        let held = EncorePresentOutcome(.suppressed(.placementDay))
        XCTAssertFalse(held.shown)
        XCTAssertEqual(held.mode, .none)
        XCTAssertEqual(held.suppressedReason, "placementDay")
    }

    // MARK: - Claim handle

    func testNewClaimHandleIsHidden() {
        let handle = EncoreClaimHandle.claim(placement: "streak")
        XCTAssertEqual(handle.stateKind, .hidden)
        XCTAssertFalse(handle.hasOffers)
        XCTAssertEqual(handle.offerCount, 0)
        XCTAssertEqual(handle.logoURLs, [])
        XCTAssertNil(handle.reminder)
    }

    func testClaimHandleForwardsSettings() {
        let handle = EncoreClaimHandle.claim(placement: "streak", useCase: .rewardUsers, autoOpen: .off)
        handle.moment = .milestone(3)
        handle.sheetHeadline = "SH"
        handle.sheetSubheadline = "SS"
        XCTAssertEqual(handle.claim.moment, .milestone(3))
        XCTAssertEqual(handle.claim.sheetHeadline, "SH")
        XCTAssertEqual(handle.claim.sheetSubheadline, "SS")
    }

    func testClaimHandleOnResultDeliversTheWrappedResultOnMain() {
        let handle = EncoreClaimHandle.claim(placement: "streak")
        let exp = expectation(description: "onResult")
        handle.onResult = { result, _ in
            XCTAssertTrue(Thread.isMainThread)
            XCTAssertEqual(result.kind, .notGranted)
            exp.fulfill()
        }
        let callback = handle.claim.onResult
        DispatchQueue.global().async { callback?(.notPresented(.noOffers)) }
        wait(for: [exp], timeout: 2)
    }

    func testTapWhileHiddenCompletesWithNoOffers() {
        let handle = EncoreClaimHandle.claim(placement: "streak")
        let exp = expectation(description: "tap")
        handle.tap(target: .button) { result, error in
            XCTAssertTrue(Thread.isMainThread)
            XCTAssertEqual(result.kind, .notGranted)
            XCTAssertEqual(result.reasonString, "no_offer_available")
            XCTAssertNil(error)
            exp.fulfill()
        }
        wait(for: [exp], timeout: 2)
    }

    func testStateChangeHandlerRunsOnceWithTheCurrentState() {
        let handle = EncoreClaimHandle.claim(placement: "streak")
        let first = expectation(description: "first state")
        let again = expectation(description: "no second call")
        again.isInverted = true
        var calls = 0
        handle.onStateChange = { h in
            XCTAssertTrue(Thread.isMainThread)
            XCTAssertEqual(h.stateKind, .hidden)
            calls += 1
            if calls == 1 { first.fulfill() } else { again.fulfill() }
        }
        wait(for: [first], timeout: 2)
        wait(for: [again], timeout: 0.3)
    }

    func testClearedOrReplacedStateHandlerGetsNoQueuedCall() {
        let handle = EncoreClaimHandle.claim(placement: "streak")
        let old = expectation(description: "old handler never runs")
        old.isInverted = true
        let replaced = expectation(description: "replacement runs once")
        handle.onStateChange = { _ in old.fulfill() }
        handle.onStateChange = { _ in replaced.fulfill() }
        wait(for: [old, replaced], timeout: 0.5)

        let cleared = expectation(description: "cleared handler never runs")
        cleared.isInverted = true
        handle.onStateChange = { _ in cleared.fulfill() }
        handle.onStateChange = nil
        wait(for: [cleared], timeout: 0.5)
    }

    func testBindingUnbindsOnce() {
        let handle = EncoreClaimHandle.claim(placement: "streak")
        let view = UIView(frame: CGRect(x: 0, y: 0, width: 100, height: 44))
        let before = view.subviews.count
        let binding = handle.bind(view, handlesTap: true)
        XCTAssertGreaterThan(view.subviews.count, before)
        XCTAssertTrue(view.accessibilityTraits.contains(.button))
        binding.unbind()
        binding.unbind()
        XCTAssertEqual(view.subviews.count, before)
        XCTAssertFalse(view.accessibilityTraits.contains(.button))
    }
}
