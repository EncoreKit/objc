import XCTest
import SwiftUI
import UIKit
import Encore
@testable import EncoreObjC

final class EncoreParityModelTests: XCTestCase {

    func testAppearanceMapsEveryField() {
        let a = EncoreAppearance()
        a.accentColor = "#111111"; a.backgroundColor = "#222222"; a.backgroundEndColor = "#333333"
        a.surfaceColor = "#444444"; a.textColor = "#555555"; a.secondaryTextColor = "#666666"
        a.trackColor = "#777777"; a.onAccentColor = "#888888"; a.borderColor = "#999999"
        a.colorScheme = .dark; a.shadow = .flat
        a.fontFamily = "Brand"; a.countdownFontFamily = "Mono"
        a.cornerRadius = 12; a.borderWidth = 1.5
        a.backgroundImage = "https://example.com/bg.png"; a.iconImage = "https://example.com/icon.png"
        a.backgroundImageCapInsets = NSValue(uiEdgeInsets: UIEdgeInsets(top: 1, left: 2, bottom: 3, right: 4))
        a.sheetHeadingFontFamily = "Heading"; a.sheetBodyFontFamily = "Body"

        let s = a.swift
        XCTAssertEqual(s.accentColor, "#111111")
        XCTAssertEqual(s.backgroundColor, "#222222")
        XCTAssertEqual(s.backgroundEndColor, "#333333")
        XCTAssertEqual(s.surfaceColor, "#444444")
        XCTAssertEqual(s.textColor, "#555555")
        XCTAssertEqual(s.secondaryTextColor, "#666666")
        XCTAssertEqual(s.trackColor, "#777777")
        XCTAssertEqual(s.onAccentColor, "#888888")
        XCTAssertEqual(s.borderColor, "#999999")
        XCTAssertEqual(s.colorScheme, .dark)
        XCTAssertEqual(s.shadow, .flat)
        XCTAssertEqual(s.fontFamily, "Brand")
        XCTAssertEqual(s.countdownFontFamily, "Mono")
        XCTAssertEqual(s.cornerRadius, 12)
        XCTAssertEqual(s.borderWidth, 1.5)
        XCTAssertEqual(s.backgroundImage, "https://example.com/bg.png")
        XCTAssertEqual(s.iconImage, "https://example.com/icon.png")
        XCTAssertEqual(s.backgroundImageCapInsets, EdgeInsets(top: 1, leading: 2, bottom: 3, trailing: 4))
        XCTAssertEqual(s.sheet?.headingFontFamily, "Heading")
        XCTAssertEqual(s.sheet?.bodyFontFamily, "Body")
    }

    func testEmptyAppearanceKeepsEveryDefault() {
        XCTAssertEqual(EncoreAppearance().swift, AppearanceConfig())
    }

    func testEveryColorSchemeAndShadowMaps() {
        XCTAssertNil(EncoreColorScheme.unspecified.swift)
        let schemes: [(EncoreColorScheme, AppearanceConfig.ColorScheme)] = [(.system, .system), (.light, .light), (.dark, .dark)]
        XCTAssertEqual(schemes.count, AppearanceConfig.ColorScheme.allCases.count, "bridge every ColorScheme")
        for (objc, swift) in schemes { XCTAssertEqual(objc.swift, swift, "\(objc.rawValue)") }
        XCTAssertNil(EncoreShadowStyle.unspecified.swift)
        let shadows: [(EncoreShadowStyle, EncoreShadow)] = [(.flat, .flat), (.soft, .soft), (.strong, .strong)]
        XCTAssertEqual(shadows.count, EncoreShadow.allCases.count, "bridge every EncoreShadow")
        for (objc, swift) in shadows { XCTAssertEqual(objc.swift, swift, "\(objc.rawValue)") }
    }

    func testEveryMomentFactoryMaps() {
        XCTAssertEqual(EncoreMoment.streak(7).swift, .streak(7))
        XCTAssertEqual(EncoreMoment.milestone(3).swift, .milestone(3))
        XCTAssertEqual(EncoreMoment.lapse(days: 14).swift, .lapse(days: 14))
        XCTAssertEqual(EncoreMoment.paywallAbandon(2).swift, .paywallAbandon(2))
        XCTAssertEqual(EncoreMoment.purchase(amount: 9.99, currency: "EUR").swift, .purchase(amount: 9.99, currency: "EUR"))
        XCTAssertEqual(EncoreMoment.purchase(amount: 9.99, currency: nil).swift, .purchase(amount: 9.99, currency: nil))
        XCTAssertEqual(EncoreMoment.action("photo_saved", count: 5).swift, .action("photo_saved", count: 5))
        XCTAssertEqual(EncoreMoment.action("photo_saved", count: nil).swift, .action("photo_saved", count: nil))
        XCTAssertEqual(EncoreMoment.custom("quiz", value: 0.5).swift, .custom("quiz", value: 0.5))
        XCTAssertEqual(EncoreMoment.custom("quiz", value: nil).swift, .custom("quiz", value: nil))
    }

    func testPresentationOutcomeCarriesTheWrappedResult() throws {
        let outcome = try XCTUnwrap(EncorePlacementOutcome(.presentation(placementId: "level_end", result: .notPresented(.noOffers)),
                                             unlockMode: .optimistic))
        XCTAssertEqual(outcome.kind, .presentation)
        XCTAssertEqual(outcome.placementId, "level_end")
        XCTAssertEqual(outcome.result?.kind, .notGranted)
        XCTAssertEqual(outcome.result?.reasonString, "no_offer_available")
        XCTAssertNil(outcome.transactionId)
    }

    func testStrictUnlockVerifiedOutcomeCarriesTheTransaction() throws {
        let outcome = try XCTUnwrap(EncorePlacementOutcome(.strictUnlockVerified(transactionId: "t1"), unlockMode: .strict))
        XCTAssertEqual(outcome.kind, .strictUnlockVerified)
        XCTAssertEqual(outcome.transactionId, "t1")
        XCTAssertNil(outcome.placementId)
        XCTAssertNil(outcome.result)
    }

    func testSwitchesReadOffMainReturnTheLastWriteWithoutWaiting() {
        let switches = Switches()
        switches.write(\.enabled, false)
        let exp = expectation(description: "background read")
        DispatchQueue.global().async {
            XCTAssertFalse(switches.read(\.enabled) { true }, "off main: the stored value, not the live one")
            XCTAssertTrue(switches.read(\.claimEnabled) { false }, "defaults to on")
            exp.fulfill()
        }
        wait(for: [exp], timeout: 2)
        XCTAssertTrue(switches.read(\.enabled) { true }, "on main: the live value")
    }
}
