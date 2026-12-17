#import <XCTest/XCTest.h>
@import EncoreObjC;

/// Locks NS_ENUM raw values. These values are part of the public ABI —
/// a patch release must NOT reorder them. When the Swift SDK adds new cases,
/// append to the end (never renumber) and add assertions here.
@interface EncoreEnumTests : XCTestCase
@end

@implementation EncoreEnumTests

- (void)testLogLevelRawValues {
    XCTAssertEqual(EncoreLogLevelNone,  0);
    XCTAssertEqual(EncoreLogLevelError, 1);
    XCTAssertEqual(EncoreLogLevelWarn,  2);
    XCTAssertEqual(EncoreLogLevelInfo,  3);
    XCTAssertEqual(EncoreLogLevelDebug, 4);
}

- (void)testUnlockModeRawValues {
    XCTAssertEqual(EncoreUnlockModeOptimistic, 0);
    XCTAssertEqual(EncoreUnlockModeStrict,     1);
}

- (void)testEntitlementScopeRawValues {
    XCTAssertEqual(EncoreEntitlementScopeAll,      0);
    XCTAssertEqual(EncoreEntitlementScopeVerified, 1);
}

- (void)testEntitlementKindRawValues {
    XCTAssertEqual(EncoreEntitlementKindFreeTrial, 0);
    XCTAssertEqual(EncoreEntitlementKindDiscount,  1);
    XCTAssertEqual(EncoreEntitlementKindCredit,    2);
}

- (void)testEntitlementUnitRawValues {
    XCTAssertEqual(EncoreEntitlementUnitUnspecified, 0);
    XCTAssertEqual(EncoreEntitlementUnitMonths,      1);
    XCTAssertEqual(EncoreEntitlementUnitDays,        2);
    XCTAssertEqual(EncoreEntitlementUnitPercent,     3);
    XCTAssertEqual(EncoreEntitlementUnitDollars,     4);
}

- (void)testPresentationKindRawValues {
    XCTAssertEqual(EncorePresentationKindGranted,    0);
    XCTAssertEqual(EncorePresentationKindNotGranted, 1);
    XCTAssertEqual(EncorePresentationKindError,      2);
    XCTAssertEqual(EncorePresentationKindPendingVerification, 3);
}

- (void)testUseCaseRawValues {
    XCTAssertEqual(EncoreUseCaseReduceChurn, 0);
    XCTAssertEqual(EncoreUseCaseRewardUsers, 1);
}

- (void)testPurchaseOutcomeRawValues {
    XCTAssertEqual(EncorePurchaseOutcomePurchased, 0);
    XCTAssertEqual(EncorePurchaseOutcomeCancelled, 1);
    XCTAssertEqual(EncorePurchaseOutcomePending,   2);
}

- (void)testNotGrantedReasonRawValues {
    XCTAssertEqual(EncoreNotGrantedReasonNone,              0);
    XCTAssertEqual(EncoreNotGrantedReasonUserTappedClose,   1);
    XCTAssertEqual(EncoreNotGrantedReasonUserSwipedDown,    2);
    XCTAssertEqual(EncoreNotGrantedReasonUserTappedOutside, 3);
    XCTAssertEqual(EncoreNotGrantedReasonUserCancelled,     4);
    XCTAssertEqual(EncoreNotGrantedReasonLastOfferDeclined, 5);
    XCTAssertEqual(EncoreNotGrantedReasonDismissed,         6);
    XCTAssertEqual(EncoreNotGrantedReasonNoOffersAvailable, 7);
    XCTAssertEqual(EncoreNotGrantedReasonUnsupportedOS,     8);
    XCTAssertEqual(EncoreNotGrantedReasonExperimentControl, 9);
    XCTAssertEqual(EncoreNotGrantedReasonCooldown,           10);
    XCTAssertEqual(EncoreNotGrantedReasonFlowCompleted,      11);
    XCTAssertEqual(EncoreNotGrantedReasonInterrupted,        12);
    XCTAssertEqual(EncoreNotGrantedReasonAlreadyPresenting,  13);
    XCTAssertEqual(EncoreNotGrantedReasonUseCaseUnavailable, 14);
    XCTAssertEqual(EncoreNotGrantedReasonDisabled,           15);
    XCTAssertEqual(EncoreNotGrantedReasonNotConfigured,      16);
    XCTAssertEqual(EncoreNotGrantedReasonError,              17);
}

- (void)testErrorCodeRawValues {
    XCTAssertEqual(EncoreErrorCodeTransportNetwork,         100);
    XCTAssertEqual(EncoreErrorCodeTransportPersistence,     101);
    XCTAssertEqual(EncoreErrorCodeProtocolHTTP,             200);
    XCTAssertEqual(EncoreErrorCodeProtocolAPI,              201);
    XCTAssertEqual(EncoreErrorCodeProtocolDecoding,         202);
    XCTAssertEqual(EncoreErrorCodeIntegrationNotConfigured, 300);
    XCTAssertEqual(EncoreErrorCodeIntegrationInvalidApiKey, 301);
    XCTAssertEqual(EncoreErrorCodeIntegrationInvalidURL,    302);
    XCTAssertEqual(EncoreErrorCodeDomain,                   400);
}

- (void)testColorSchemeRawValues {
    XCTAssertEqual(EncoreColorSchemeUnspecified, 0);
    XCTAssertEqual(EncoreColorSchemeSystem,      1);
    XCTAssertEqual(EncoreColorSchemeLight,       2);
    XCTAssertEqual(EncoreColorSchemeDark,        3);
}

- (void)testShadowStyleRawValues {
    XCTAssertEqual(EncoreShadowStyleUnspecified, 0);
    XCTAssertEqual(EncoreShadowStyleFlat,        1);
    XCTAssertEqual(EncoreShadowStyleSoft,        2);
    XCTAssertEqual(EncoreShadowStyleStrong,      3);
}

- (void)testPlacementLocationRawValues {
    XCTAssertEqual(EncorePlacementLocationHome,         0);
    XCTAssertEqual(EncorePlacementLocationSettings,     1);
    XCTAssertEqual(EncorePlacementLocationResults,      2);
    XCTAssertEqual(EncorePlacementLocationInFlow,       3);
    XCTAssertEqual(EncorePlacementLocationNotification, 4);
    XCTAssertEqual(EncorePlacementLocationEmail,        5);
    XCTAssertEqual(EncorePlacementLocationCustom,       6);
}

- (void)testTriggerStyleRawValues {
    XCTAssertEqual(EncoreTriggerStyleEmbedded,   0);
    XCTAssertEqual(EncoreTriggerStyleStandalone, 1);
}

- (void)testOutcomeKindRawValues {
    XCTAssertEqual(EncoreOutcomeKindPresentation,         0);
    XCTAssertEqual(EncoreOutcomeKindStrictUnlockVerified, 1);
}

- (void)testTriggerAlignmentRawValues {
    XCTAssertEqual(EncoreTriggerAlignmentCenter,   0);
    XCTAssertEqual(EncoreTriggerAlignmentLeading,  1);
    XCTAssertEqual(EncoreTriggerAlignmentTrailing, 2);
}

- (void)testAutoOpenRawValues {
    XCTAssertEqual(EncoreAutoOpenUnspecified, 0);
    XCTAssertEqual(EncoreAutoOpenOff,         1);
}

- (void)testTriggerIconRawValues {
    XCTAssertEqual(EncoreTriggerIconGift,    0);
    XCTAssertEqual(EncoreTriggerIconAppIcon, 1);
    XCTAssertEqual(EncoreTriggerIconNone,    2);
}

- (void)testClaimTargetRawValues {
    XCTAssertEqual(EncoreClaimTargetButton, 0);
    XCTAssertEqual(EncoreClaimTargetCard,   1);
    XCTAssertEqual(EncoreClaimTargetArrow,  2);
}

- (void)testClaimStateKindRawValues {
    XCTAssertEqual(EncoreClaimStateKindHidden,   0);
    XCTAssertEqual(EncoreClaimStateKindGifts,    1);
    XCTAssertEqual(EncoreClaimStateKindReminder, 2);
    XCTAssertEqual(EncoreClaimStateKindThanks,   3);
}

- (void)testPresentedModeRawValues {
    XCTAssertEqual(EncorePresentedModeNone,       0);
    XCTAssertEqual(EncorePresentedModePopup,      1);
    XCTAssertEqual(EncorePresentedModeHalfSheet,  2);
    XCTAssertEqual(EncorePresentedModeFullScreen, 3);
}

@end
