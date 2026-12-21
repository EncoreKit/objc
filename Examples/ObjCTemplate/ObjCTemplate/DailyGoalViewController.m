#import "DailyGoalViewController.h"
#import "EncoreIdentity.h"
@import EncoreObjC;

@implementation DailyGoalViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Daily goal";
    self.view.backgroundColor = UIColor.systemBackgroundColor;

    UIButton *complete = [UIButton buttonWithType:UIButtonTypeSystem];
    [complete setTitle:@"Complete today's goal" forState:UIControlStateNormal];
    [complete addTarget:self action:@selector(dailyGoalCompleted) forControlEvents:UIControlEventTouchUpInside];

    NSMutableArray<UIView *> *buttons = [NSMutableArray arrayWithObject:complete];
    // Only an app with sign-in has a logout. Without sign-in the install id is the user for good, so
    // calling reset would switch to a new anonymous id until the next launch identifies the install again.
    if ([EncoreIdentity appHasSignIn]) {
        UIButton *logOut = [UIButton buttonWithType:UIButtonTypeSystem];
        [logOut setTitle:@"Log out" forState:UIControlStateNormal];
        [logOut addTarget:self action:@selector(logOutTapped) forControlEvents:UIControlEventTouchUpInside];
        [buttons addObject:logOut];
    }

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:buttons];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 24;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [stack.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
    ]];
}

#pragma mark - Step 4: the reward moment

/// Call this where your app records that the user hit their daily goal.
- (void)dailyGoalCompleted {
    // Offers show on iOS 17 and later. On iOS 15 and 16 skip Encore; your own flow carries on.
    // (Without this check, show would complete at once with NotGranted and reason "unsupported_ios".)
    if (!EncoreClient.isSupported) {
        return;
    }

    __weak typeof(self) weakSelf = self;
    [[[[[EncoreClient shared] placement:@"daily_goal_completed"]
        useCase:EncoreUseCaseRewardUsers]
        headline:@"You hit your daily goal!"]
        showWithCompletion:^(EncorePresentationResult *result, NSError *error) {
            // Runs once, on the main thread, when the sheet closes (or at once if nothing was shown).
            switch (result.kind) {
                case EncorePresentationKindGranted:
                    // The only case that unlocks. reasonString: "verified", "claimed" or "purchased".
                    [weakSelf unlockRewardWithTransactionId:result.transactionId];
                    break;
                case EncorePresentationKindPendingVerification:
                    // Strict unlock mode only: claimed, but the server has not confirmed it. Do not unlock.
                    break;
                case EncorePresentationKindNotGranted:
                    // Nothing to unlock: no offers, closed without claiming, already showing, and so on.
                    break;
                case EncorePresentationKindError:
                    // Network or setup problem. The app keeps running; log it.
                    NSLog(@"[Encore] daily_goal_completed failed: %@", error);
                    break;
            }
        }];
}

/// Your app's reward. transactionId is set when the claim has one; keep it for support lookups.
- (void)unlockRewardWithTransactionId:(nullable NSString *)transactionId {
    NSLog(@"[Encore] reward unlocked (transaction %@)", transactionId ?: @"none");
}

#pragma mark - Step 5: log out

- (void)logOutTapped {
    // Your own sign-out first, then:
    [EncoreIdentity userDidLogOut];
}

@end
