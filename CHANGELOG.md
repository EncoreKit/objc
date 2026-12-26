# Changelog

## 0.4.0

### Changed

- Pins EncoreKit 2.12.0 (was 2.11.3). The EncoreKit pod now declares iOS 15, so CocoaPods installs on Xcode 27 need no `post_install` block.
- `hasOffersWithCompletion:` follows EncoreKit 2.12.0: for the Reduce churn use case it now answers YES when offers exist, instead of always NO. It answers NO when the user is held out, for example in a control group. It runs EncoreKit's `load()`, so it holds the offers for `show` and logs experiment exposure as `show` does: ask when you decide to show the entry, not in a loop.

## 0.3.1

### Fixed

- Pins EncoreKit 2.11.3 (was 2.11.0). It fixes a freeze on iOS 17.4 to 17.7 when a sheet with a full-screen design opens. No API change.

## 0.3.0

### Added

- Builder parity with EncoreKit 2.11.0 on `EncorePlacementBuilder`: `headline:`, `subheadline:`, `cta:`, `decline:`, `badge:`, `appearance:` (`EncoreAppearance`), `moment:` (`EncoreMoment`), `location:`, `trigger:`, `onLoadingStateChange:`, `prefetch` and `makeViewControllerWithResult:completion:`.
- Trigger components: `EncoreGiftsButtonView`, `EncoreClaimReminderView` and the generic `-[EncoreTriggerHostView initWithTriggerId:placement:]`, with `EncoreGiftsButtonState`, `EncoreTriggerAlignment`, `EncoreAutoOpen` and `EncoreTriggerIcon`.
- Custom UI claim: `EncoreClaimHandle` (state, `onStateChange`, `bindView:handlesTap:`, `tapWithTarget:completion:`, `presentWithCompletion:`, `dismiss`), with `EncoreClaimReminderInfo`, `EncoreClaimBinding`, `EncorePresentOutcome`, `EncoreClaimTarget`, `EncoreClaimStateKind` and `EncorePresentedMode`.
- On `EncoreClient`: `isEnabled`, `isClaimEnabled`, `+setPersonalization:`, `setLanguage:`, `clearLanguage` and `observeOutcomes:` (`EncorePlacementOutcome`, `EncoreOutcomeObserver`).

### Fixed

- The strict-mode advice: `isActive:scope:completion:` alone also counts unverified claims. `observeOutcomes:` now reports a late verification, after which `isActive:scope:completion:` gives the concrete grant.
- The README and runbook no longer mention `#import <EncoreObjC/EncoreObjC.h>`, which does not exist. Use `@import EncoreObjC;`.

## 0.2.1

### Added

- `-[EncorePlacementBuilder hasOffersWithCompletion:]`: whether `showWithCompletion:` would find reward offers for this user now, on the main thread. It is always NO for the default reduce-churn use case, so select `EncoreUseCaseRewardUsers` first.

## 0.2.0

Builds against EncoreKit 2.11.0 (was 1.4.42).

### Install

- CocoaPods trunk is read-only, so EncoreObjC and EncoreKit now come from `https://github.com/EncoreKit/cocoapods-specs.git`. Add `:source` to both pod lines (see README).
- Swift Package Manager is now a supported install: `https://github.com/EncoreKit/objc`.

### Added

- `EncorePresentationKindError`: `showWithCompletion:` now always passes a non-nil result, and an `NSError` only when the kind is error.
- `EncorePresentationKindPendingVerification` (value 3): with `EncoreUnlockModeStrict`, a claim the server has not verified yet comes back as pending, not granted. Unlock only on `EncorePresentationKindGranted`.
- `EncorePresentationResult.reasonString` (`"verified"`, `"claimed"`, `"purchased"`, or EncoreKit's dismissal / not-presented / error wire value), `isVerified`, and the claimed offer's `offerId`, `campaignId`, `advertiserName` and `transactionId`.
- `-[EncorePlacementBuilder useCase:]` with `EncoreUseCase` (reduce churn, reward users).
- `EncoreNotGrantedReason` values 10-17: `Cooldown`, `FlowCompleted`, `Interrupted`, `AlreadyPresenting`, `UseCaseUnavailable`, `Disabled`, `NotConfigured`, `Error`. Values 0-9 are unchanged.
- `EncoreClient.isSupported` (offers need iOS 17).
- `-[EncoreClient onPurchaseRequestWithResult:]` with `EncorePurchaseOutcome` (purchased, cancelled, pending).
- `EncoreUserAttributes.age`.
- Swift package tests for the result mapping and the purchase adapter, run in CI.

### Changed

- `EncoreOptions.unlockMode` is now forwarded to EncoreKit (it was ignored). Under strict, an unverified claim is `EncorePresentationKindPendingVerification`; under optimistic it is granted with reason `"claimed"`.
- Every call can be made from any thread; work runs on the main thread, and completions are delivered there.
- Showing a placement before `configureWithApiKey:options:` completes with kind error and reason `EncoreNotGrantedReasonNotConfigured`.

### Removed or no longer populated

- `-[EncoreClient onPassthrough:]`: EncoreKit 2.x has no passthrough callback.
- `EncorePresentationResult.entitlement` is unavailable (a compile error): 2.x results carry no entitlement, and from Obj-C it read as 0 (`EncoreEntitlementKindFreeTrial`) on every grant. Use `-isActive:scope:completion:`.
- `EncoreNotGrantedReasonUserTappedOutside` is no longer produced (the value stays reserved).

## 0.1.0

First release, against EncoreKit 1.4.42.
