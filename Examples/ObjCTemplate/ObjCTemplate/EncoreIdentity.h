#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Step 3 and step 5: who the user is, and forgetting them on logout.
///
/// Encore only needs a stable, opaque id. Never pass an email, a name, a phone number,
/// an age or any other personal attribute.
@interface EncoreIdentity : NSObject

/// Call once at launch, right after configure.
/// - App with sign-in: identifies the signed-in user, if there is one. A signed-out user stays anonymous.
/// - App without sign-in: identifies this install with `installId`.
+ (void)identifyAtLaunch;

/// Call right after the user signs in, with your app's stable user id (your database id, not an email).
+ (void)userDidSignIn:(NSString *)appUserId;

/// Call when the user logs out. Encore forgets the user and starts a new anonymous one.
+ (void)userDidLogOut;

/// A random id made once per install and kept in the Keychain. Holds nothing about the person.
+ (NSString *)installId;

@end

NS_ASSUME_NONNULL_END
