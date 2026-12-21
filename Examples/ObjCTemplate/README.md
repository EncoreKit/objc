# Objective-C integration template

A small Objective-C app that shows the whole Encore integration for a reward moment: the user
completes their daily goal, Encore offers a gift, and the app unlocks its own reward only when
an offer is granted. Copy the pieces you need into your app.

Built on **EncoreObjC 0.3.0** (which pulls EncoreKit 2.11.0). Minimum deployment target **iOS 15.0**.

| File | What it shows |
|:-----|:--------------|
| `ObjCTemplate/AppDelegate.m` | Step 2: configure with a test or live key |
| `ObjCTemplate/EncoreIdentity.m` | Step 3: identify with a stable id; step 5: reset on logout |
| `ObjCTemplate/DailyGoalViewController.m` | Step 4: the `daily_goal_completed` placement; step 5: the logout button (shown only with sign-in) |

Open `ObjCTemplate.xcodeproj` and run it on a simulator, or build from the command line:

```sh
xcodebuild -project ObjCTemplate.xcodeproj -scheme ObjCTemplate \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' build
```

## 1. Install

**Swift Package Manager.** In Xcode, choose **File > Add Package Dependencies...**, enter
`https://github.com/EncoreKit/objc`, set the rule to **Up to Next Minor Version** from `0.3.0`, and
add the **EncoreObjC** library to your app target. This template is set up that way. In a manifest:

```swift
.package(url: "https://github.com/EncoreKit/objc", .upToNextMinor(from: "0.3.0"))
```

**CocoaPods.** Put Encore's spec repo first and the CocoaPods CDN second at the top of your `Podfile`,
then add the pod:

```ruby
source 'https://github.com/EncoreKit/cocoapods-specs.git'
source 'https://cdn.cocoapods.org/'

platform :ios, '15.0'
use_frameworks!

target 'YourApp' do
  pod 'EncoreObjC', '~> 0.3.0'
end
```

Run `pod install --repo-update`. The CocoaPods trunk only has EncoreObjC up to 0.1.0, so without
Encore's spec repo you get the old version. Once you list any `source`, CocoaPods stops adding the
CDN for you, so keep the second line or your other pods will not resolve. EncoreObjC pins the exact
EncoreKit it needs, so you do not list EncoreKit yourself. With Xcode 27 or later, also add the
`post_install` block from the [main README](../../README.md#cocoapods) that lifts pod targets to iOS 15.0.

Import it in each Objective-C file that calls Encore:

```objc
@import EncoreObjC;
```

## 2. Configure (AppDelegate)

```objc
#if DEBUG
static NSString *const kEncoreApiKey = @"pk_test_REPLACE_WITH_YOUR_TEST_KEY";
#else
static NSString *const kEncoreApiKey = @"pk_live_REPLACE_WITH_YOUR_LIVE_KEY";
#endif

EncoreOptions *options = [EncoreOptions new];
#if DEBUG
options.logLevel = EncoreLogLevelInfo;
#endif
[[EncoreClient shared] configureWithApiKey:kEncoreApiKey options:options];
```

Call it once in `application:didFinishLaunchingWithOptions:`, before anything else Encore. Later
calls are ignored. Both keys are publishable and are in the Encore dashboard under your project's
settings. Debug builds use the test key; release builds use the live key and log nothing.

## 3. Identify

```objc
[[EncoreClient shared] identifyWithUserId:appUserId attributes:nil];
```

Call it right after configure. Use **one** of these ids:

- **Your app has sign-in:** your own stable user id (your database id), right after sign-in and at
  launch while the user is still signed in. A signed-out user is not identified; Encore keeps an
  anonymous id for them.
- **Your app has no sign-in:** a random per-install id. `+[EncoreIdentity installId]` makes one UUID
  per install and keeps it in the Keychain, so the user keeps the same id across launches. It makes
  a new id only when the Keychain says there is none. If the Keychain cannot be read on a launch (for
  example a prewarm before the first unlock after a reboot), it returns `nil` and the template skips
  identify on that launch instead of making a second id. An id that an earlier version of this
  template kept in `NSUserDefaults` is still read, so those installs keep their id.

Pass `attributes:nil`. Do not send an email, name, phone number, date of birth or any other personal
attribute. Encore accepts some attribute keys only from apps whose audience allows them, and the id
alone is enough for offers and rewards to work. Never use an email as the user id.

If your app is for children, note that with no age stored Encore cannot apply its under-13 and 13 to
17 filters, so pass the user's age through `EncoreUserAttributes.age` when you know it (whole years;
for an age band, its lowest end, for example `@13` for 13 to 17).

`EncoreIdentity.m` has a `kAppHasSignIn` switch and a `currentSignedInUserId` hook for your session store.

## 4. Show the reward when the daily goal is completed

```objc
if (!EncoreClient.isSupported) {
    return;   // iOS 15 and 16: no offers. Your app carries on as usual.
}
[[[[[EncoreClient shared] placement:@"daily_goal_completed"]
    useCase:EncoreUseCaseRewardUsers]
    headline:@"You hit your daily goal!"]
    showWithCompletion:^(EncorePresentationResult *result, NSError *error) {
        if (result.kind == EncorePresentationKindGranted) {
            [self unlockRewardWithTransactionId:result.transactionId];
        }
    }];
```

Offers show on **iOS 17 and later**. The app still installs and runs on iOS 15 and 16;
`EncoreClient.isSupported` is `NO` there, so the template skips Encore and nothing appears. (If you
call `show` anyway, it completes at once with `NotGranted` and reason `unsupported_ios`.)

`useCase:EncoreUseCaseRewardUsers` marks this as a thank-you moment rather than a churn save.
`headline:` sets the sheet's headline; a served layout shows it where it places a headline.

### What the completion means

The completion runs once, on the main thread, when the sheet closes, or straight away if nothing
was shown. Look at `result.kind`:

| `result.kind` | Meaning | What to do |
|:--------------|:--------|:-----------|
| `EncorePresentationKindGranted` | The user claimed an offer (or bought through the sheet). `result.reasonString` is `"verified"`, `"claimed"` or `"purchased"`. | **Unlock the reward.** This is the only case that unlocks. |
| `EncorePresentationKindNotGranted` | Nothing to unlock: no offers right now, the user closed the sheet, a sheet was already showing, or iOS below 17. `result.reasonString` says which, for example `"no_offer_available"` or `"close_button"`. | Nothing. Your normal flow continues. |
| `EncorePresentationKindPendingVerification` | Only with `EncoreUnlockModeStrict`: the user claimed but the server has not confirmed it yet. The template uses the default (optimistic) mode, so you will not see this. | Do not unlock. |
| `EncorePresentationKindError` | A network or setup problem, for example `show` before configure. `error` has the details. | Log it. The SDK never crashes your app. |

`result.transactionId` is set when the claim has one; keep it if you want to look a claim up with Encore support.

## 5. Reset on logout

```objc
[[EncoreClient shared] reset];
```

Call it when the user logs out. Encore clears that user's local state (cached offers, entitlements,
pending claims) and starts a new anonymous id, so the next person on the device starts clean. Call
`identifyWithUserId:attributes:` again when someone signs in. Apps without sign-in never call it.

## Testing with your `pk_test_` key

Run a Debug build (it uses the test key) on an **iOS 17 or later** simulator or device. The test
key skips geo-filtering, so offers appear wherever you are. With `EncoreLogLevelInfo` the Xcode
console shows what Encore is doing.

1. **Launch.** The console shows Encore configuring and identifying, with no errors.
2. **Complete the goal, close the sheet.** Tap *Complete today's goal*, then close the sheet without
   claiming. Expect `NotGranted` and no reward.
3. **Complete the goal, claim an offer.** Tap it again and claim an offer. Expect `Granted` and the
   `reward unlocked` log line. To repeat the cycle for the same user, call
   `-[EncoreClient revokeEntitlementsWithCompletion:]` in a debug build.
4. **Older iOS.** Run on an iOS 15 or 16 simulator and tap the button. Nothing appears and nothing breaks.
5. **Log out (sign-in setup only).** Set `kAppHasSignIn` to `YES`, tap *Log out*, then complete the goal
   again. Encore treats this as a new anonymous user. In the no-sign-in setup there is no *Log out*
   button, because those apps never call `reset`.
6. **Relaunch.** In the no-sign-in setup, the install id stays the same across launches. It changes
   only when the app is deleted and the Keychain item is gone.

Before you ship, make sure release builds use the `pk_live_` key and that no email or other personal attribute is
sent anywhere in your `identify` calls.
