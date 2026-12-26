# EncoreObjC

Objective-C overlay for the [Encore iOS SDK](https://github.com/EncoreKit/ios-sdk). Thin wrapper: zero business logic, only `@objc`-compatible types bridged over `EncoreKit`.

## Requirements

- iOS 15.0 or later to install. Offers show on iOS 17 and later; on older versions `show` completes at once with `EncorePresentationKindNotGranted` and reason `unsupported_ios`, so your own fallback can run. `EncoreClient.isSupported` tells you up front.
- Xcode 16 or later.

## Install

### Swift Package Manager

In Xcode, choose **File > Add Package Dependencies...**, enter `https://github.com/EncoreKit/objc`, set the rule to **Up to Next Minor Version** from `0.3.1`, and add the **EncoreObjC** library to your app target. In a manifest:

```swift
.package(url: "https://github.com/EncoreKit/objc", .upToNextMinor(from: "0.3.1"))
```

SPM pulls EncoreKit (`EncoreKit/ios-sdk-binary`) at the exact version this bridge was built against.

### CocoaPods

Add both lines to your app target in the `Podfile`:

```ruby
pod 'EncoreObjC', '~> 0.3.1', :source => 'https://github.com/EncoreKit/cocoapods-specs.git'
pod 'EncoreKit', :source => 'https://github.com/EncoreKit/cocoapods-specs.git'
```

Then `pod install --repo-update`. CocoaPods trunk is read-only, so EncoreObjC and EncoreKit are published to Encore's spec repo. With `:source`, CocoaPods looks for those two pods there only; your other pods still resolve from trunk. The `EncoreKit` line has no version: EncoreObjC pins the exact one.

On Xcode releases whose minimum deployment target is above iOS 14 (Xcode 27 and later), the `EncoreKit` pod target fails with "deployment target ... is set to 14.0". Lift pod targets to 15.0:

```ruby
post_install do |installer|
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      if config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'].to_f < 15.0
        config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '15.0'
      end
    end
  end
end
```

## Quick Start

```objc
@import EncoreObjC;

// In AppDelegate didFinishLaunching:
EncoreOptions *opts = [EncoreOptions new];
opts.logLevel = EncoreLogLevelInfo;
[[EncoreClient shared] configureWithApiKey:@"pk_live_…" options:opts];

// After auth, with your app's stable user id (no login? a per-install UUID you keep in the Keychain).
// Pass attributes:nil: no email or other personal attributes (see below).
[[EncoreClient shared] identifyWithUserId:currentUser.id attributes:nil];

// Show a placement (add `useCase:EncoreUseCaseRewardUsers` before show for a reward moment):
[[[EncoreClient shared] placement:@"paywall_abandon"]
    showWithCompletion:^(EncorePresentationResult *result, NSError *error) {
        switch (result.kind) {
            case EncorePresentationKindGranted:             /* unlock; reasonString is "verified", "claimed" (optimistic only) or "purchased" */ break;
            case EncorePresentationKindPendingVerification: /* strict only: claimed, not verified yet. Do NOT unlock */ break;
            case EncorePresentationKindNotGranted:          /* e.g. "no_offer_available", "close_button" */ break;
            case EncorePresentationKindError:               NSLog(@"[Encore] %@", error); break;
        }
    }];

// Reward moments only: ask first, then show only when there are offers (always NO for reduce churn):
EncorePlacementBuilder *reward = [[[EncoreClient shared] placement:@"level_end"] useCase:EncoreUseCaseRewardUsers];
[reward hasOffersWithCompletion:^(BOOL available) {
    if (available) { /* show your entry point, then [reward showWithCompletion:...] */ }
}];

// Optional: copy, brand colours and why you show offers now:
EncoreAppearance *look = [EncoreAppearance new];
look.accentColor = @"#5671FF";
[[[[reward headline:@"7 day streak!"] cta:@"Pick a gift"] appearance:look] moment:[EncoreMoment streak:7]];

// A Gifts Button whose look Encore serves (main thread). The view keeps its blocks, so capture self weakly:
__weak typeof(self) weakSelf = self;
EncoreGiftsButtonView *gifts = [[EncoreGiftsButtonView alloc] initWithPlacement:@"streak"];
gifts.moment = [EncoreMoment streak:7];
gifts.onResult = ^(EncorePresentationResult *result, NSError *error) {
    if (result.kind == EncorePresentationKindGranted) { [weakSelf unlockReward]; }
};
gifts.translatesAutoresizingMaskIntoConstraints = NO;
[self.view addSubview:gifts];
[NSLayoutConstraint activateConstraints:@[  // pin the width; the height follows the look
    [gifts.leadingAnchor constraintEqualToAnchor:self.view.layoutMarginsGuide.leadingAnchor],
    [gifts.trailingAnchor constraintEqualToAnchor:self.view.layoutMarginsGuide.trailingAnchor],
    [gifts.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
]];

// Or your own button: read the handle's state, draw it, and bind your view (keep both alive):
self.claim = [EncoreClaimHandle claimWithPlacement:@"streak"];
self.claim.onStateChange = ^(EncoreClaimHandle *h) { weakSelf.myButton.hidden = !h.hasOffers; };
self.binding = [self.claim bindView:self.myButton handlesTap:YES];

// Check an entitlement:
EncoreEntitlement *trial = [EncoreEntitlement freeTrialWithValue:nil unit:EncoreEntitlementUnitUnspecified];
[[EncoreClient shared] isActive:trial scope:EncoreEntitlementScopeVerified completion:^(BOOL active) {
    // ...
}];
```

Unlock only on `EncorePresentationKindGranted`. With `opts.unlockMode = EncoreUnlockModeStrict`, a claim the server has not verified yet (for example the user closed the sheet while it was verifying) comes back as `EncorePresentationKindPendingVerification`, not granted. Do not unlock on `isActive:scope:completion:` alone either: both scopes count a claim that is not verified yet. To learn of a verification that arrives after the sheet closed, possibly on a later launch, call `observeOutcomes:` on the main thread early (for example right after configure). On `EncoreOutcomeKindStrictUnlockVerified`, Encore has refreshed the entitlements: call `isActive:scope:completion:` with `EncoreEntitlementScopeVerified` for the entitlement you grant, and unlock when it is active. With the default optimistic mode, a claim on the device is granted with reason `"claimed"`.

Identify with an opaque id only. Do not send an email, name, phone number or other personal attribute: Encore accepts some attribute keys only from apps whose audience allows them, and offers and rewards work with the id alone. A children's app that knows the user's age should pass it as `age`, since with no stored age Encore cannot apply its under-13 and 13 to 17 filters. Call `reset` when the user logs out.

For a complete, buildable Objective-C app that follows these steps (install, configure, identify, a reward placement, reset), see [`Examples/ObjCTemplate`](Examples/ObjCTemplate).

Every client and builder method can be called from any thread, and every completion runs on the main thread. The trigger views and `EncoreClaimHandle` are UIKit objects: use them on the main thread. Import with `@import EncoreObjC;`, which works with both installs.

## Supported Surface

See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the full Swift→Obj-C mapping. The few Swift-only APIs are listed there; callers wanting those should use [EncoreKit](https://github.com/EncoreKit/ios-sdk) directly from Swift.

## Compatibility

| EncoreObjC | EncoreKit | iOS |
|:-----------|:----------|:----|
| `0.3.1`    | `2.11.3`  | 15+ (offers on 17+) |
| `0.3.0`    | `2.11.0`  | 15+ (offers on 17+) |
| `0.2.x`    | `2.11.0`  | 15+ (offers on 17+) |
| `0.1.x`    | `1.4.42`  | 15+ |

Upgrading from 0.1.x: see [`CHANGELOG.md`](CHANGELOG.md).

## Development

See [`docs/runbooks/local-development.md`](docs/runbooks/local-development.md).

## License

MIT, see [LICENSE](LICENSE).
