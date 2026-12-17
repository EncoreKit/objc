#import <XCTest/XCTest.h>
@import EncoreObjC;

@interface EncoreObjCBridgeTests : XCTestCase
@end

@implementation EncoreObjCBridgeTests

- (void)testSharedSingletonExists {
    XCTAssertNotNil([EncoreClient shared]);
    XCTAssertEqual([EncoreClient shared], [EncoreClient shared], @"shared should be a singleton");
}

// The Swift package tests (Tests/EncoreObjCTests) check what these calls hand to
// EncoreKit; the tests here check the Obj-C surface compiles and runs. A Swift
// @objc method cannot raise an Obj-C exception, so these calls are made bare
// rather than wrapped in XCTAssertNoThrow.

- (void)testConfigureAndIdentifyDoNotCrash {
    EncoreOptions *opts = [[EncoreOptions alloc] init];
    opts.logLevel = EncoreLogLevelNone;
    opts.unlockMode = EncoreUnlockModeOptimistic;

    [[EncoreClient shared] configureWithApiKey:@"pk_test_bridge" options:opts];

    EncoreUserAttributes *attrs = [[EncoreUserAttributes alloc] init];
    attrs.email = @"bridge-test@encorekit.com";
    attrs.subscriptionTier = @"free";
    attrs.age = @30;
    attrs.custom = @{@"plan": @"trial"};
    [[EncoreClient shared] identifyWithUserId:@"bridge-test" attributes:attrs];
    [[EncoreClient shared] setUserAttributes:attrs];
}

- (void)testConfigureAndIdentifyFromBackgroundThreadDoNotCrash {
    XCTestExpectation *exp = [self expectationWithDescription:@"background calls return"];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^{
        [[EncoreClient shared] configureWithApiKey:@"pk_test_bridge" options:nil];
        [[EncoreClient shared] identifyWithUserId:@"bridge-test-bg" attributes:nil];
        [[EncoreClient shared] reset];
        [exp fulfill];
    });
    [self waitForExpectations:@[exp] timeout:5.0];
}

- (void)testPlacementReturnsBuilder {
    EncorePlacementBuilder *b = [[EncoreClient shared] placement:@"unit_test_placement"];
    XCTAssertNotNil(b);
    XCTAssertTrue([b isKindOfClass:[EncorePlacementBuilder class]]);
    XCTAssertNotNil([[EncoreClient shared] placement:nil]);
    XCTAssertEqual([b useCase:EncoreUseCaseRewardUsers], b, @"useCase: returns the builder for chaining");
}

// Called from a background queue; the wait covers EncoreKit's 10s config and 60s offers timeouts.
- (void)testHasOffersFromBackgroundThreadCompletesOnMainThread {
    XCTestExpectation *exp = [self expectationWithDescription:@"hasOffers completes"];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^{
        EncorePlacementBuilder *b = [[[EncoreClient shared] placement:@"unit_test_placement"] useCase:EncoreUseCaseRewardUsers];
        [b hasOffersWithCompletion:^(BOOL available) {
            XCTAssertTrue([NSThread isMainThread], @"completions must run on the main thread");
            [exp fulfill];
        }];
    });
    [self waitForExpectations:@[exp] timeout:90.0];
}

- (void)testIsSupportedMatchesOSVersion {
    BOOL expected = [[NSProcessInfo processInfo]
        isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion){17, 0, 0}];
    XCTAssertEqual(EncoreClient.isSupported, expected);
}

- (void)testIsActiveCompletesOnMainThread {
    XCTestExpectation *exp = [self expectationWithDescription:@"isActive completes"];
    EncoreEntitlement *ent = [EncoreEntitlement freeTrialWithValue:nil unit:EncoreEntitlementUnitUnspecified];
    [[EncoreClient shared] isActive:ent scope:EncoreEntitlementScopeVerified completion:^(BOOL active) {
        XCTAssertTrue([NSThread isMainThread], @"completions must run on the main thread");
        [exp fulfill];
    }];
    [self waitForExpectations:@[exp] timeout:10.0];
}

- (void)testEntitlementFactoryMethods {
    EncoreEntitlement *ft = [EncoreEntitlement freeTrialWithValue:@7 unit:EncoreEntitlementUnitDays];
    XCTAssertEqual(ft.kind, EncoreEntitlementKindFreeTrial);
    XCTAssertEqualObjects(ft.value, @7);
    XCTAssertEqual(ft.unit, EncoreEntitlementUnitDays);

    EncoreEntitlement *d = [EncoreEntitlement discountWithValue:@20 unit:EncoreEntitlementUnitPercent];
    XCTAssertEqual(d.kind, EncoreEntitlementKindDiscount);
    XCTAssertEqualObjects(d.value, @20);

    EncoreEntitlement *c = [EncoreEntitlement creditWithValue:nil unit:EncoreEntitlementUnitUnspecified];
    XCTAssertEqual(c.kind, EncoreEntitlementKindCredit);
    XCTAssertNil(c.value);
    XCTAssertEqual(c.unit, EncoreEntitlementUnitUnspecified);
}

- (void)testPurchaseRequestModel {
    EncorePurchaseRequest *r = [[EncorePurchaseRequest alloc] initWithProductId:@"p1"
                                                                    placementId:@"pl"
                                                                   promoOfferId:nil];
    XCTAssertEqualObjects(r.productId, @"p1");
    XCTAssertEqualObjects(r.placementId, @"pl");
    XCTAssertNil(r.promoOfferId);
}

- (void)testPurchaseHandlerRegistrationKeepsTheBlockUncalled {
    // Registering only stores the handler: EncoreKit calls it when the user buys,
    // never at registration. What a call reports is checked in the Swift package
    // tests (EncoreClientForwardingTests).
    __block NSInteger calls = 0;
    [[EncoreClient shared] onPurchaseRequest:^(EncorePurchaseRequest *request,
                                               void (^done)(NSError *)) {
        calls += 1;
        done(nil);
    }];
    [[EncoreClient shared] onPurchaseRequestWithResult:^(EncorePurchaseRequest *request,
                                                         void (^done)(EncorePurchaseOutcome, NSError *)) {
        calls += 1;
        done(EncorePurchaseOutcomeCancelled, nil);
    }];
    XCTestExpectation *exp = [self expectationWithDescription:@"main queue drained"];
    dispatch_async(dispatch_get_main_queue(), ^{ [exp fulfill]; });
    [self waitForExpectations:@[exp] timeout:2.0];
    XCTAssertEqual(calls, 0);
}

- (void)testBuilderSettersChainAndReturnTheBuilder {
    EncoreAppearance *appearance = [EncoreAppearance new];
    appearance.accentColor = @"#5671FF";
    appearance.colorScheme = EncoreColorSchemeDark;
    appearance.shadow = EncoreShadowStyleSoft;
    appearance.cornerRadius = @12;
    appearance.backgroundImageCapInsets = [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(1, 2, 3, 4)];
    appearance.sheetBodyFontFamily = @"Brand";
    appearance.sheetHeadingFontFamily = @"Brand Display";
    appearance.backgroundColor = @"#000000";
    appearance.backgroundEndColor = @"#111111";
    appearance.surfaceColor = @"#222222";
    appearance.textColor = @"#FFFFFF";
    appearance.secondaryTextColor = @"#CCCCCC";
    appearance.trackColor = @"#333333";
    appearance.onAccentColor = @"#FFFFFF";
    appearance.fontFamily = @"Brand";
    appearance.countdownFontFamily = @"Brand Mono";
    appearance.borderWidth = @1;
    appearance.borderColor = @"#444444";
    appearance.backgroundImage = @"https://example.com/bg.png";
    appearance.iconImage = @"https://example.com/icon.png";

    EncorePlacementBuilder *b = [[EncoreClient shared] placement:@"unit_test_placement"];
    XCTAssertEqual([b headline:@"H"], b);
    XCTAssertEqual([b subheadline:@"S"], b);
    XCTAssertEqual([b cta:@"C"], b);
    XCTAssertEqual([b decline:@"D"], b);
    XCTAssertEqual([b badge:@"B"], b);
    XCTAssertEqual([b appearance:appearance], b);
    XCTAssertEqual([b moment:[EncoreMoment streak:7]], b);
    XCTAssertEqual([b location:EncorePlacementLocationInFlow], b);
    XCTAssertEqual([b trigger:EncoreTriggerStyleEmbedded], b);
    XCTAssertEqual([b onLoadingStateChange:^(BOOL loading) {}], b);
    [b prefetch];
}

- (void)testMomentFactoriesMakeMoments {
    NSArray<EncoreMoment *> *moments = @[
        [EncoreMoment streak:7], [EncoreMoment milestone:3], [EncoreMoment lapseDays:14],
        [EncoreMoment paywallAbandon:2], [EncoreMoment purchaseAmount:9.99 currency:@"EUR"],
        [EncoreMoment action:@"photo_saved" count:@5], [EncoreMoment custom:@"quiz" value:nil],
    ];
    XCTAssertEqual(moments.count, 7u);
    XCTAssertNotNil([EncoreMoment purchaseAmount:9.99 currency:nil]);
}

// Called from a background queue; the wait covers EncoreKit's 10s config and 60s offers timeouts.
- (void)testMakeViewControllerCompletesOnMainThread {
    XCTestExpectation *exp = [self expectationWithDescription:@"makeViewController completes"];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^{
        [[[EncoreClient shared] placement:@"unit_test_placement"]
            makeViewControllerWithResult:^(EncorePresentationResult *result, NSError *error) {}
                              completion:^(UIViewController *controller) {
            XCTAssertTrue([NSThread isMainThread], @"completions must run on the main thread");
            [exp fulfill];
        }];
    });
    [self waitForExpectations:@[exp] timeout:90.0];
}

- (void)testClientSwitchesLanguageAndOutcomes {
    EncoreClient *client = [EncoreClient shared];
    client.isClaimEnabled = NO;
    XCTAssertFalse(client.isClaimEnabled);
    client.isClaimEnabled = YES;
    XCTAssertTrue(client.isClaimEnabled);
    client.isEnabled = NO;
    XCTAssertFalse(client.isEnabled);
    client.isEnabled = YES;
    XCTAssertTrue(client.isEnabled);

    [EncoreClient setPersonalization:YES];
    [client setLanguage:@"fr"];
    [client clearLanguage];

    EncoreOutcomeObserver *observer = [client observeOutcomes:^(EncorePlacementOutcome *outcome) {}];
    XCTAssertNotNil(observer);
    [observer cancel];
}

- (void)testGiftsButtonViewSettersAndCallbacks {
    EncoreGiftsButtonView *button = [[EncoreGiftsButtonView alloc] initWithPlacement:@"streak"];
    XCTAssertTrue([button isKindOfClass:[UIView class]]);
    XCTAssertEqual(button.useCase, EncoreUseCaseRewardUsers);
    button.moment = [EncoreMoment streak:7];
    button.appearance = [EncoreAppearance new];
    button.autoOpen = EncoreAutoOpenOff;
    button.icon = EncoreTriggerIconAppIcon;
    button.alignment = EncoreTriggerAlignmentLeading;
    button.values = @{@"minutes": @"60"};
    button.headline = @"7 day streak!";
    button.subheadline = @"Pick a gift";
    button.cta = @"Open";
    button.sheetHeadline = @"Your gift";
    button.sheetSubheadline = @"From our partners";
    button.hostState = [EncoreGiftsButtonState lockedCompleted:3 of:7];
    button.hostState = [EncoreGiftsButtonState lockedWithProgress:@0.5];
    button.hostState = EncoreGiftsButtonState.ready;
    button.hostState = EncoreGiftsButtonState.done;
    button.onShowingChange = ^(BOOL showing) {};
    button.onResult = ^(EncorePresentationResult *result, NSError *error) {};
    XCTAssertEqualObjects(button.values, @{@"minutes": @"60"});
    XCTAssertEqualObjects(button.headline, @"7 day streak!");
    XCTAssertEqual(button.autoOpen, EncoreAutoOpenOff);
}

- (void)testTriggerViewUseCaseAndReasonedInit {
    EncoreGiftsButtonView *button = [[EncoreGiftsButtonView alloc] initWithPlacement:@"streak"
                                                                            useCase:EncoreUseCaseReduceChurn];
    XCTAssertEqual(button.useCase, EncoreUseCaseReduceChurn);
    button.useCase = EncoreUseCaseRewardUsers;
    XCTAssertEqual(button.useCase, EncoreUseCaseRewardUsers);
    XCTAssertEqualObjects(button.sheetHeadline, nil);
    button.sheetHeadline = @"Your gift";
    XCTAssertEqualObjects(button.sheetHeadline, @"Your gift");
}

- (void)testClaimReminderInfoExposesItsFields {
    // Encore makes it from a live claim; check the Obj-C surface it promises.
    for (NSString *name in @[@"advertiserName", @"logoURL", @"perk", @"claimedAt", @"deadline", @"claimCount", @"transactionId"]) {
        XCTAssertTrue([EncoreClaimReminderInfo instancesRespondToSelector:NSSelectorFromString(name)], @"%@", name);
    }
}

- (void)testGenericTriggerInits {
    EncoreTriggerHostView *trigger = [[EncoreTriggerHostView alloc] initWithTriggerId:@"giftsButton"
                                                                            placement:@"milestone_reached"];
    XCTAssertEqual(trigger.useCase, EncoreUseCaseRewardUsers);
    EncoreTriggerHostView *churn = [[EncoreTriggerHostView alloc] initWithTriggerId:@"giftsButton"
                                                                          placement:@"milestone_reached"
                                                                            useCase:EncoreUseCaseReduceChurn];
    XCTAssertEqual(churn.useCase, EncoreUseCaseReduceChurn);
}

- (void)testClaimReminderViewInits {
    EncoreClaimReminderView *reminder = [[EncoreClaimReminderView alloc] initWithPlacement:@"home"
                                                                                  useCase:EncoreUseCaseRewardUsers];
    XCTAssertTrue([reminder isKindOfClass:[EncoreTriggerHostView class]]);
    XCTAssertNotNil([[EncoreClaimReminderView alloc] initWithPlacement:@"home"]);
}

- (void)testClaimHandleSurface {
    EncoreClaimHandle *handle = [EncoreClaimHandle claimWithPlacement:@"streak"
                                                              useCase:EncoreUseCaseRewardUsers
                                                             autoOpen:EncoreAutoOpenUnspecified];
    XCTAssertEqual(handle.stateKind, EncoreClaimStateKindHidden);
    XCTAssertFalse(handle.hasOffers);
    XCTAssertEqual(handle.offerCount, 0);
    XCTAssertEqual(handle.logoURLs.count, 0u);
    XCTAssertNil(handle.reminder);
    handle.moment = [EncoreMoment milestone:3];
    handle.sheetHeadline = @"Your gift";
    handle.sheetSubheadline = @"From our partners";
    handle.onResult = ^(EncorePresentationResult *result, NSError *error) {};
    handle.onStateChange = ^(EncoreClaimHandle *h) {};
    [handle setVisible:1.0];
    [handle dismiss];

    UIView *myButton = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 100, 44)];
    EncoreClaimBinding *binding = [handle bindView:myButton handlesTap:YES];
    [binding unbind];

    XCTestExpectation *tapped = [self expectationWithDescription:@"tap completes"];
    [handle tapWithTarget:EncoreClaimTargetButton completion:^(EncorePresentationResult *result, NSError *error) {
        XCTAssertTrue([NSThread isMainThread]);
        XCTAssertEqual(result.kind, EncorePresentationKindNotGranted);
        [tapped fulfill];
    }];
    XCTestExpectation *presented = [self expectationWithDescription:@"present completes"];
    [handle presentWithCompletion:^(EncorePresentOutcome *outcome) {
        XCTAssertTrue([NSThread isMainThread]);
        XCTAssertFalse(outcome.shown);
        XCTAssertEqual(outcome.mode, EncorePresentedModeNone);
        NSArray<NSString *> *expected = @[@"noLook", @"unavailable", @"unsupportedOS", @"disabled", @"background", @"sheetUp"];
        XCTAssertTrue([expected containsObject:outcome.suppressedReason], @"%@", outcome.suppressedReason);
        [presented fulfill];
    }];
    [self waitForExpectations:@[tapped, presented] timeout:90.0];
    XCTAssertNotNil([EncoreClaimHandle claimWithPlacement:@"streak"]);
}

@end
