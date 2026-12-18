#import "EncoreIdentity.h"
#import <Security/Security.h>
@import EncoreObjC;

// Set to YES if your app has its own sign-in. Then Encore uses your user id, and only after sign-in.
// Leave NO if it has none. Then Encore uses a per-install id, so the user keeps the same id across launches.
static BOOL const kAppHasSignIn = NO;

static NSString *const kInstallIdAccount = @"encore.install-id";

@implementation EncoreIdentity

+ (void)identifyAtLaunch {
    if (kAppHasSignIn) {
        NSString *userId = [self currentSignedInUserId];
        if (userId.length > 0) {
            [self userDidSignIn:userId];
        }
        // Signed out: do nothing. Encore keeps an anonymous id until sign-in.
    } else {
        [[EncoreClient shared] identifyWithUserId:[self installId] attributes:nil];
    }
}

+ (void)userDidSignIn:(NSString *)appUserId {
    if (appUserId.length == 0) {
        return;   // Encore ignores an empty id; never fall back to an email.
    }
    // attributes:nil on purpose. Do not build an EncoreUserAttributes with email or other personal fields.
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

+ (NSString *)installId {
    NSString *existing = [self keychainInstallId];
    if (existing.length > 0) {
        return existing;
    }
    // Keychain unavailable (rare): keep the id in NSUserDefaults so it is still stable.
    NSString *fallback = [NSUserDefaults.standardUserDefaults stringForKey:kInstallIdAccount];
    if (fallback.length > 0) {
        return fallback;
    }
    NSString *fresh = [NSUUID UUID].UUIDString;
    if (![self storeKeychainInstallId:fresh]) {
        [NSUserDefaults.standardUserDefaults setObject:fresh forKey:kInstallIdAccount];
    }
    return fresh;
}

+ (NSDictionary *)keychainQuery {
    return @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: NSBundle.mainBundle.bundleIdentifier ?: @"app",
        (__bridge id)kSecAttrAccount: kInstallIdAccount,
    };
}

+ (nullable NSString *)keychainInstallId {
    NSMutableDictionary *query = [[self keychainQuery] mutableCopy];
    query[(__bridge id)kSecReturnData] = @YES;
    query[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitOne;
    CFTypeRef data = NULL;
    if (SecItemCopyMatching((__bridge CFDictionaryRef)query, &data) != errSecSuccess || data == NULL) {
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
