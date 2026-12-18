#import "AppDelegate.h"
#import "EncoreIdentity.h"
#import "DailyGoalViewController.h"
@import EncoreObjC;

// Step 2: your publishable keys from the Encore dashboard. Placeholders: paste your own.
// Debug builds use the test key, so nothing you do while developing counts as live traffic.
#if DEBUG
static NSString *const kEncoreApiKey = @"pk_test_REPLACE_WITH_YOUR_TEST_KEY";
#else
static NSString *const kEncoreApiKey = @"pk_live_REPLACE_WITH_YOUR_LIVE_KEY";
#endif

@implementation AppDelegate

- (BOOL)application:(UIApplication *)application
    didFinishLaunchingWithOptions:(NSDictionary<UIApplicationLaunchOptionsKey, id> *)launchOptions {

    // Step 2: configure once, as early as possible. Later calls are ignored.
    EncoreOptions *options = [EncoreOptions new];
#if DEBUG
    options.logLevel = EncoreLogLevelInfo;   // Xcode console shows what Encore does. Release keeps the default (none).
#endif
    [[EncoreClient shared] configureWithApiKey:kEncoreApiKey options:options];

    // Step 3: identify the user, after configure. See EncoreIdentity.m for the rules.
    [EncoreIdentity identifyAtLaunch];

    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController =
        [[UINavigationController alloc] initWithRootViewController:[DailyGoalViewController new]];
    [self.window makeKeyAndVisible];
    return YES;
}

@end
