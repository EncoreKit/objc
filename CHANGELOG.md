# Changelog

## 0.2.0

Builds against EncoreKit 2.11.0 (was 1.4.42).

### Install

- CocoaPods trunk is read-only, so EncoreObjC and EncoreKit now come from `https://github.com/EncoreKit/cocoapods-specs.git`. Add `:source` to both pod lines (see README).
- Swift Package Manager is now a supported install: `https://github.com/EncoreKit/objc`.

### Added

- `EncorePresentationKindError`: `showWithCompletion:` now always passes a non-nil result, and an `NSError` only when the kind is error.
- `EncorePresentationResult.reasonString` (EncoreKit's wire values, as on React Native and Flutter), `isVerified`, and the claimed offer's `offerId`, `campaignId`, `advertiserName` and `transactionId`.
- `-[EncorePlacementBuilder useCase:]` with `EncoreUseCase` (reduce churn, reward users).
- `EncoreNotGrantedReason` values 10-17: `Cooldown`, `FlowCompleted`, `Interrupted`, `AlreadyPresenting`, `UseCaseUnavailable`, `Disabled`, `NotConfigured`, `Error`. Values 0-9 are unchanged.
- `EncoreClient.isSupported` (offers need iOS 17).
- `-[EncoreClient onPurchaseRequestWithResult:]` with `EncorePurchaseOutcome` (purchased, cancelled, pending).
- `EncoreUserAttributes.age`.
- Swift package tests for the result mapping and the purchase adapter, run in CI.

### Changed

- `EncoreOptions.unlockMode` is now forwarded to EncoreKit (it was ignored).
- Every call can be made from any thread; work runs on the main thread, and completions are delivered there.
- Showing a placement before `configureWithApiKey:options:` completes with kind error and reason `EncoreNotGrantedReasonNotConfigured`.

### Removed or no longer populated

- `-[EncoreClient onPassthrough:]`: EncoreKit 2.x has no passthrough callback.
- `EncorePresentationResult.entitlement` is deprecated and always nil: 2.x results carry no entitlement. Use `-isActive:scope:completion:`.
- `EncoreNotGrantedReasonUserTappedOutside` is no longer produced (the value stays reserved).

## 0.1.0

First release, against EncoreKit 1.4.42.
