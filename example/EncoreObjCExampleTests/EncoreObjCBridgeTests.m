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

@end
