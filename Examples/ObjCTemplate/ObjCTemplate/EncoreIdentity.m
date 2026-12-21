#import "EncoreIdentity.h"
#import <Security/Security.h>
@import EncoreObjC;

// Set to YES if your app has its own sign-in. Then Encore uses your user id, and only after sign-in.
// Leave NO if it has none. Then Encore uses a per-install id, so the user keeps the same id across launches.
static BOOL const kAppHasSignIn = NO;

static NSString *const kInstallIdAccount = @"encore.install-id";

@implementation EncoreIdentity

+ (BOOL)appHasSignIn {
    return kAppHasSignIn;
}

+ (void)identifyAtLaunch {
    if (kAppHasSignIn) {
        NSString *userId = [self currentSignedInUserId];
        if (userId.length > 0) {
            [self userDidSignIn:userId];
        }
        // Signed out: do nothing. Encore keeps an anonymous id until sign-in.
    } else {
        NSString *installId = [self installId];
        if (installId.length > 0) {
            [[EncoreClient shared] identifyWithUserId:installId attributes:nil];
        }
        // nil: the Keychain could not be read on this launch (for example a prewarm before the
        // first unlock after a reboot). Skip identify; the next launch reads the same id again.
    }
}

+ (void)userDidSignIn:(NSString *)appUserId {
    if (appUserId.length == 0) {
        return;   // Encore ignores an empty id; never fall back to an email.
    }
    // attributes:nil on purpose. Do not build an EncoreUserAttributes with email or other personal fields.
    // Children's app that knows the user's age? See "3. Identify" in the README.
    [[EncoreClient shared] identifyWithUserId:appUserId attributes:nil];
}

+ (void)userDidLogOut {
    // Step 5: clears the user's local Encore state (cached offers, entitlements, pending claims)
    // and switches to a fresh anonymous id, so the next person on this device starts clean.
    [[EncoreClient shared] reset];
}

/// Replace with your app's signed-in user id (for example from your session store). nil when signed out.
+ (nullable NSString *)currentSignedInUserId {
    return nil;
}

#pragma mark - Per-install id

+ (nullable NSString *)installId {
    OSStatus status = errSecSuccess;
    NSString *existing = [self keychainInstallIdWithStatus:&status];
    if (existing.length > 0) {
        return existing;
    }
    if (status != errSecItemNotFound) {
        // The Keychain could not be read (for example errSecInteractionNotAllowed before the first
        // unlock after a reboot). The id may well exist, so never make a new one here.
        return nil;
    }
    // No Keychain id yet. Earlier versions of this template kept the id in NSUserDefaults when the
    // Keychain refused it; keep using that id so those installs stay the same user.
    NSString *legacy = [NSUserDefaults.standardUserDefaults stringForKey:kInstallIdAccount];
    if (legacy.length > 0) {
        return legacy;
    }
    NSString *fresh = [NSUUID UUID].UUIDString;
    // Use the new id only once it is stored, so the next launch reads the same one.
    return [self storeKeychainInstallId:fresh] ? fresh : nil;
}

+ (NSDictionary *)keychainQuery {
    return @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: NSBundle.mainBundle.bundleIdentifier ?: @"app",
        (__bridge id)kSecAttrAccount: kInstallIdAccount,
    };
}

/// Only errSecItemNotFound in `status` means "no id yet". Any other failure means "unknown right now".
+ (nullable NSString *)keychainInstallIdWithStatus:(OSStatus *)status {
    NSMutableDictionary *query = [[self keychainQuery] mutableCopy];
    query[(__bridge id)kSecReturnData] = @YES;
    query[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitOne;
    CFTypeRef data = NULL;
    *status = SecItemCopyMatching((__bridge CFDictionaryRef)query, &data);
    if (*status != errSecSuccess || data == NULL) {
        if (data != NULL) {
            CFRelease(data);
        }
        return nil;
    }
    NSData *bytes = (__bridge_transfer NSData *)data;
    return [[NSString alloc] initWithData:bytes encoding:NSUTF8StringEncoding];
}

+ (BOOL)storeKeychainInstallId:(NSString *)installId {
    NSMutableDictionary *item = [[self keychainQuery] mutableCopy];
    item[(__bridge id)kSecValueData] = [installId dataUsingEncoding:NSUTF8StringEncoding];
    item[(__bridge id)kSecAttrAccessible] = (__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly;
    return SecItemAdd((__bridge CFDictionaryRef)item, NULL) == errSecSuccess;
}

@end
