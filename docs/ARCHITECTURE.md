# Architecture

EncoreObjC is a thin `@objc` overlay over the Swift [`EncoreKit`](https://github.com/EncoreKit/ios-sdk) SDK. It holds no business logic — every method is a type-translation shim between the Swift public surface and Objective-C idioms.

## Why an Overlay Module?

Three choices were on the table:

1. **Annotate `EncoreKit` in place** — add `@objc` / `NSObject` to the Swift SDK's public types. Rejected: forces `NSObject` inheritance on `Encore`, flattens `Entitlement`'s associated-value enum, cascades through `UserAttributes`/`Options` structs. Contaminates the canonical Swift API.
2. **Source generate from Swift** — parse `EncoreKit.swiftinterface` and emit bridges. Rejected: brittle for associated-value enums; maintenance cost exceeds what the bridge saves.
3. **Overlay module** — a separate pod that `import Encore` and exposes `@objc` wrappers. Same pattern as [PSPDFKit/Nutrient](https://www.nutrient.io/blog/first-class-swift-api-for-objective-c-frameworks/). **This is what we chose.**

Benefits:

- Swift SDK stays pure (no `NSObject` inheritance, no `@objc` constraint on public types).
- The overlay sees only the `public` surface — `internal import OpenAPIRuntime` (SE-0409) in `EncoreKit` already ensures no generated types can leak into our bridge, even accidentally.
- Ships as source (CocoaPods pod or Swift package): no XCFramework slicing, compiles at consumer install time. The wrapper is <500 LOC of thin shims.
- EncoreKit's facade is `@MainActor`. Every bridged method hops to the main thread itself and delivers completions there, so Obj-C callers can use any thread.

## Bridge Mapping

### Core Facade

| Obj-C (EncoreObjC) | Swift (EncoreKit) | Notes |
|:---|:---|:---|
| `EncoreClient` class | `Encore` class | `@objc(EncoreClient)` — avoids Swift/Obj-C name collision |
| `+[EncoreClient shared]` | `Encore.shared` | singleton |
| `-configureWithApiKey:options:` | `configure(apiKey:purchaseController:options:)` | `options:` is `EncoreOptions *` (may be `nil`); a registered purchase handler is passed as the controller |
| `-identifyWithUserId:attributes:` | `identify(userId:attributes:)` | |
| `-setUserAttributes:` | `setUserAttributes(_:)` | |
| `-reset` | `reset()` | |
| `+isSupported` | `Encore.isSupported` | offers need iOS 17 |
| `-placement:` | `Encore.placement(_:)` | returns `EncorePlacementBuilder *`; the Swift builder is made on the main thread at `show` |
| `-[EncorePlacementBuilder showWithCompletion:]` | `show(resume:)` | result always non-nil; `NSError` only when kind is error |
| `-[EncorePlacementBuilder useCase:]` | `useCase(_:)` | returns the builder; applied at `show` |
| `-[EncorePlacementBuilder showAndForget]` | `show(resume:)` | result ignored |
| `-[EncorePlacementBuilder hasOffersWithCompletion:]` | `hasOffers()` | completion on the main thread; NO for reduce churn |
| `-isActive:scope:completion:` | `isActive(_:in:) async -> Bool` | completion on main |
| `-revokeEntitlementsWithCompletion:` | `revokeEntitlements() async throws` | NSError on failure |
| `-onPurchaseRequest:` | `EncorePurchaseController` | `done(nil)` = purchased, `done(error)` = throws |
| `-onPurchaseRequestWithResult:` | `EncorePurchaseController` | reports purchased / cancelled / pending |

EncoreKit takes the purchase controller at `configure`. A handler registered before `configureWithApiKey:options:` is passed by that call; one registered after it is passed by calling `configure` again with the first key and options, which EncoreKit treats as a controller registration (it logs that it ignored the duplicate configure).

### Value Types

| Obj-C class | Swift type | Bridging strategy |
|:---|:---|:---|
| `EncoreOptions` | `Encore.Options` (struct) | `@objc` class, `logLevel` + `unlockMode` NS_ENUMs |
| `EncoreUserAttributes` | `UserAttributes` (struct) | `@objc` class with nullable `NSString` properties + `custom: NSDictionary` |
| `EncorePurchaseRequest` | `PurchaseRequest` (struct) | `@objc` class, all-`NSString` |
| `EncoreEntitlement` | `Entitlement` (enum w/ associated values) | `@objc` class: `kind` NS_ENUM + nullable `NSNumber *value` + `unit` NS_ENUM |
| `EncorePresentationResult` | `PresentationResult` (enum w/ associated values) | `@objc` class: `kind` NS_ENUM + `reason` NS_ENUM + `reasonString` + `isVerified` + claimed offer's `offerId` / `campaignId` / `advertiserName` / `transactionId` |

### NS_ENUMs

| Obj-C | Swift |
|:---|:---|
| `EncoreLogLevel` | `Encore.LogLevel` (Int raw) |
| `EncoreUnlockMode` | `UnlockMode` (rebuilt as Int raw) |
| `EncoreEntitlementScope` | `EntitlementScope` (rebuilt as Int raw) |
| `EncoreEntitlementKind` | `Entitlement` cases flattened (`freeTrial`/`discount`/`credit`) |
| `EncoreEntitlementUnit` | `EntitlementUnit` + `.unspecified` sentinel for Swift `nil` |
| `EncorePresentationKind` | `granted` / `notGranted` / `error` / `pendingVerification`, see below |
| `EncoreNotGrantedReason` | `DismissReason` + `NotPresentedReason` (rebuilt as Int raw) with `.none` sentinel |
| `EncorePurchaseOutcome` | `EncorePurchaseResult` |
| `EncoreUseCase` | `UseCase` |

### Presentation result mapping

The mapping depends on the configured unlock mode only for an advertiser `.claimed` outcome. EncoreKit 2.11.0 reports the same `AdvertiserOutcome` in both modes, and in strict mode it stages `.claimed` before verification polls, so a sheet closed mid-poll ends on `.claimed`. The bridge reports that as `pendingVerification`, never `granted`. This keeps the claim distinct from both a grant and "nothing claimed", as the React Native and Flutter bridges do (they pass `advertiser.type == "claimed"` through and the app decides). Apps check `isActive:scope:completion:` with the verified scope to learn when the server confirms it.

`reasonString` values: `verified` and `claimed` match the advertiser stage names React Native and Flutter report (`advertiser.type`); `purchased` matches their publisher outcome; not-granted strings are the `DismissReason` and `NotPresentedReason` wire values; error strings are the error type. The React Native and Flutter bridges return the structured outcome rather than one reason string, so this single string is specific to Obj-C.

| Swift `PresentationResult` | `kind` | `reasonString` |
|:---|:---|:---|
| `.presented`, advertiser `.verified` | granted | `verified` (`isVerified` = YES) |
| `.presented`, advertiser `.claimed`, optimistic mode | granted | `claimed` |
| `.presented`, publisher `.purchased` (no claim, a failed claim, or a strict unverified claim) | granted | `purchased` |
| `.presented`, advertiser `.claimed`, strict mode | pendingVerification | `claimed` |
| `.presented`, advertiser `.failed(e)` | error | the error type (`network_error`, ...) |
| `.presented`, otherwise | notGranted | the dismissal raw value (`close_button`, `swipe_dismiss`, ...) |
| `.notPresented(.error(e))` | error | the error type (`network_error`, ...) |
| `.notPresented(.notConfigured)` | error | `not_configured` |
| `.notPresented(other)` | notGranted | `no_offer_available`, `unsupported_ios`, `already_presenting`, `experiment_control`, `use_case_unavailable`, `disabled` |

### Errors

`EncoreError` is mapped to `NSError` by hand (`EncoreError+Bridge.swift`). The bridged `NSError` has:

- `domain` = `EncoreErrorInfo.domain` (`com.encorekit.EncoreError`)
- `code` = one of `EncoreErrorCode` raw values
- `userInfo[NSLocalizedDescriptionKey]` = human-readable message
- `userInfo[NSUnderlyingErrorKey]` = wrapped system error, when present
- `userInfo[EncoreErrorInfo.statusKey]` = HTTP status, when applicable (`api`/`http`)
- `userInfo[EncoreErrorInfo.apiCodeKey]` = API error code, when applicable (`api`)
- `userInfo[EncoreErrorInfo.messageKey]` = raw server/domain message, when applicable

Obj-C usage:

```objc
[[EncoreClient shared] revokeEntitlementsWithCompletion:^(NSError *error) {
    if ([error.domain isEqualToString:EncoreErrorInfo.domain]
        && error.code == EncoreErrorCodeIntegrationNotConfigured) {
        // call configureWithApiKey: first
    }
}];
```

## Not Bridged

These Swift APIs are intentionally **Swift-only**. Consumers needing them must use `EncoreKit` directly from Swift:

- `Encore.isActivePublisher(for:in:)` — returns `AnyPublisher<Bool, Never>` (Combine). Obj-C consumers poll `isActive:scope:completion:` or subscribe to their own state.
- `Encore.outcomes` — an `AsyncStream`. The `show` completion carries each presentation's result, but not the stream's other events: no `strictUnlockVerified` (a strict claim verified after its flow ended, possibly on a later launch) and no outcome for a presentation started outside this bridge. Obj-C apps on strict mode learn of a later verification by checking `isActive:scope:completion:` with `EncoreEntitlementScopeVerified`.
- `PlacementBuilder` copy and appearance overrides (`headline`, `cta`, `appearance`, `moment`, ...), `prefetch` and `makeViewController`. Copy and behavior are server-controlled; add a wrapper here if a publisher needs one.
- `setLanguage(_:)`, `setPersonalization(_:)`, `isEnabled`, `isClaimEnabled`. `EncoreUserAttributes.language` still sets the copy language.

## Evolution

See root `README.md` → Compatibility and [`docs/runbooks/release.md`](runbooks/release.md). Summary:

| `EncoreKit` change | Bridge response | Automation |
|:---|:---|:---|
| Patch/minor (no public API change) | Patch-bump EncoreObjC, bump pin | `bump-native-sdk.yml` weekly PR |
| New public Swift API | New `@objc` wrapper + test + row in this file | Cross-SDK propagation agent (see monorepo `CLAUDE.md` §8) |
| Breaking API change | Major-bump EncoreObjC, migration note | Parity spec drives the plan |

## File Structure

```
Sources/EncoreObjC/
├── EncoreClient.swift              # @objc(EncoreClient) singleton facade
├── EncorePlacementBuilder.swift    # holds the placement id + use case; builds Encore.placement(_:) at show
├── EncoreError+Bridge.swift        # EncoreError -> NSError mapping
├── Enums.swift                     # NS_ENUM Int-raw mirrors
└── Models/
    ├── EncoreEntitlement.swift
    ├── EncorePresentationResult.swift
    ├── EncoreUserAttributes.swift
    ├── EncorePurchaseRequest.swift
    └── EncoreOptions.swift
```

No other Swift files are shipped. Internal helpers (`.swift` utilities, etc.) should live in the main Swift SDK, not here.
