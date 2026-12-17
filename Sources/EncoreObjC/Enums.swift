import Foundation
import Encore

@objc(EncoreLogLevel)
public enum EncoreLogLevel: Int {
    case none  = 0
    case error = 1
    case warn  = 2
    case info  = 3
    case debug = 4

    internal init(_ swift: Encore.LogLevel) {
        self = EncoreLogLevel(rawValue: swift.rawValue) ?? .none
    }
    internal var swift: Encore.LogLevel {
        Encore.LogLevel(rawValue: rawValue) ?? .none
    }
}

@objc(EncoreUnlockMode)
public enum EncoreUnlockMode: Int {
    case optimistic = 0
    case strict     = 1

    internal var swift: UnlockMode {
        self == .strict ? .strict : .optimistic
    }
}

@objc(EncoreEntitlementScope)
public enum EncoreEntitlementScope: Int {
    case all      = 0
    case verified = 1

    internal init(_ swift: EntitlementScope) {
        self = (swift == .verified) ? .verified : .all
    }
    internal var swift: EntitlementScope {
        self == .verified ? .verified : .all
    }
}

@objc(EncoreEntitlementKind)
public enum EncoreEntitlementKind: Int {
    case freeTrial = 0
    case discount  = 1
    case credit    = 2
}

@objc(EncoreEntitlementUnit)
public enum EncoreEntitlementUnit: Int {
    case unspecified = 0
    case months      = 1
    case days        = 2
    case percent     = 3
    case dollars     = 4

    internal init(_ swift: EntitlementUnit?) {
        guard let swift else { self = .unspecified; return }
        switch swift {
        case .months:    self = .months
        case .days:      self = .days
        case .percent:   self = .percent
        case .dollars:   self = .dollars
        @unknown default: self = .unspecified
        }
    }
    internal var swift: EntitlementUnit? {
        switch self {
        case .unspecified: return nil
        case .months:      return .months
        case .days:        return .days
        case .percent:     return .percent
        case .dollars:     return .dollars
        }
    }
}

/// What a presentation came to. Only `granted` means unlock.
@objc(EncorePresentationKind)
public enum EncorePresentationKind: Int {
    /// Unlock the reward. The server verified the claim, the user bought through the
    /// sheet, or (`EncoreUnlockModeOptimistic` only) the user claimed an offer on the device.
    case granted             = 0
    /// Nothing to unlock: no sheet was shown, or the user closed it without claiming.
    case notGranted          = 1
    /// Something failed (network, configuration, claim error). The completion's `NSError` says what.
    case error               = 2
    /// `EncoreUnlockModeStrict` only: the user claimed an offer but the server has not
    /// verified it yet. Do not unlock. `-[EncoreClient observeOutcomes:]` reports a later verification;
    /// then check the grant with `isActive:scope:completion:` (which alone also counts unverified claims).
    case pendingVerification = 3
}

/// Why a presentation ended. Values 0-9 are kept from 0.1.x; new values are appended.
@objc(EncoreNotGrantedReason)
public enum EncoreNotGrantedReason: Int {
    case none               = 0
    case userTappedClose    = 1
    case userSwipedDown     = 2
    /// Not produced by EncoreKit 2.x. Kept so the raw values stay stable.
    case userTappedOutside  = 3
    case userCancelled      = 4
    case lastOfferDeclined  = 5
    case dismissed          = 6
    case noOffersAvailable  = 7
    /// Offers need iOS 17 or later.
    case unsupportedOS      = 8
    case experimentControl  = 9
    case cooldown           = 10
    case flowCompleted      = 11
    case interrupted        = 12
    case alreadyPresenting  = 13
    case useCaseUnavailable = 14
    /// The SDK is switched off for this launch (`Encore.isEnabled`).
    case disabled           = 15
    /// `show` ran before `configureWithApiKey:options:`.
    case notConfigured      = 16
    /// An error stopped the presentation; see the completion's `NSError`.
    case error              = 17

    internal init(_ swift: DismissReason) {
        switch swift {
        case .userTappedClose:   self = .userTappedClose
        case .userSwipedDown:    self = .userSwipedDown
        case .userCancelled:     self = .userCancelled
        case .lastOfferDeclined: self = .lastOfferDeclined
        case .dismissed:         self = .dismissed
        case .cooldown:          self = .cooldown
        case .flowCompleted:     self = .flowCompleted
        case .interrupted:       self = .interrupted
        default:                 self = .dismissed
        }
    }

    internal init(_ swift: NotPresentedReason) {
        switch swift {
        case .notConfigured:      self = .notConfigured
        case .alreadyPresenting:  self = .alreadyPresenting
        case .unsupportedOS:      self = .unsupportedOS
        case .noOffers:           self = .noOffersAvailable
        case .experimentControl:  self = .experimentControl
        case .useCaseUnavailable: self = .useCaseUnavailable
        case .disabled:           self = .disabled
        case .error:              self = .error
        @unknown default:         self = .error
        }
    }
}

/// The result an `-onPurchaseRequestWithResult:` handler reports.
@objc(EncorePurchaseOutcome)
public enum EncorePurchaseOutcome: Int {
    case purchased = 0
    case cancelled = 1
    case pending   = 2

    internal var swift: EncorePurchaseResult {
        switch self {
        case .purchased: return .purchased
        case .cancelled: return .cancelled
        case .pending:   return .pending
        }
    }
}

/// Why a placement is shown. Mirrors EncoreKit's `UseCase`.
@objc(EncoreUseCase)
public enum EncoreUseCase: Int {
    /// Second-chance offer after a paywall decline or cancellation. The default.
    case reduceChurn = 0
    /// Thanking the user for something they did (a purchase, a milestone, a level).
    case rewardUsers = 1

    internal var swift: UseCase {
        switch self {
        case .reduceChurn: return .reduceChurn
        case .rewardUsers: return .rewardUsers
        }
    }
}

/// `AppearanceConfig.ColorScheme`, with `.unspecified` for Swift `nil` (keep the served palette).
@objc(EncoreColorScheme)
public enum EncoreColorScheme: Int {
    case unspecified = 0
    case system      = 1
    case light       = 2
    case dark        = 3

    internal var swift: AppearanceConfig.ColorScheme? {
        switch self {
        case .unspecified: return nil
        case .system: return .system
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// `EncoreShadow`, with `.unspecified` for Swift `nil` (keep the served shadow).
@objc(EncoreShadowStyle)
public enum EncoreShadowStyle: Int {
    case unspecified = 0
    /// No shadow, even when the look draws one.
    case flat        = 1
    case soft        = 2
    case strong      = 3

    internal var swift: EncoreShadow? {
        switch self {
        case .unspecified: return nil
        case .flat: return .flat
        case .soft: return .soft
        case .strong: return .strong
        }
    }
}

/// `PlacementLocation`: where a placement sits in your app.
@objc(EncorePlacementLocation)
public enum EncorePlacementLocation: Int {
    case home         = 0
    case settings     = 1
    case results      = 2
    case inFlow       = 3
    case notification = 4
    case email        = 5
    case custom       = 6

    internal var swift: PlacementLocation {
        switch self {
        case .home: return .home
        case .settings: return .settings
        case .results: return .results
        case .inFlow: return .inFlow
        case .notification: return .notification
        case .email: return .email
        case .custom: return .custom
        }
    }
}

/// `TriggerStyle`: your own launcher that opened the sheet.
@objc(EncoreTriggerStyle)
public enum EncoreTriggerStyle: Int {
    /// Inside a screen, popup or sheet that shows other content.
    case embedded   = 0
    /// The whole UI that appears, such as a toast or a floating badge.
    case standalone = 1

    internal var swift: TriggerStyle { self == .standalone ? .standalone : .embedded }
}

/// The kind of an `EncorePlacementOutcome`.
@objc(EncoreOutcomeKind)
public enum EncoreOutcomeKind: Int {
    /// A presentation flow ended. `placementId` and `result` are set.
    case presentation         = 0
    /// A strict-mode claim verified after its flow ended, possibly on a later launch. `transactionId` is set.
    case strictUnlockVerified = 1
}

/// `EncoreAlignment`: where a trigger's look sits when its view is wider than the look.
@objc(EncoreTriggerAlignment)
public enum EncoreTriggerAlignment: Int {
    case center   = 0
    case leading  = 1
    case trailing = 2

    internal var swift: EncoreAlignment {
        switch self {
        case .center: return .center
        case .leading: return .leading
        case .trailing: return .trailing
        }
    }
}

/// `AutoOpen?`: whether a look may open the sheet by itself.
@objc(EncoreAutoOpen)
public enum EncoreAutoOpen: Int {
    /// Encore decides. Swift `nil`.
    case unspecified = 0
    /// A look never opens the sheet by itself.
    case off         = 1

    internal var swift: AutoOpen? { self == .off ? .off : nil }
}

/// `TriggerIcon`: the icon a trigger's look draws in its gift spot.
@objc(EncoreTriggerIcon)
public enum EncoreTriggerIcon: Int {
    case gift    = 0
    case appIcon = 1
    case none    = 2

    internal var swift: TriggerIcon {
        switch self {
        case .gift: return .gift
        case .appIcon: return .appIcon
        case .none: return .none
        }
    }
}

/// `EncoreClaim.Target`: what the user tapped, as analytics reports it.
@objc(EncoreClaimTarget)
public enum EncoreClaimTarget: Int {
    case button = 0
    case card   = 1
    case arrow  = 2

    internal var swift: EncoreClaim.Target {
        switch self {
        case .button: return .button
        case .card: return .card
        case .arrow: return .arrow
        }
    }
}

/// The case of `EncoreClaim.State`: what your own view should draw.
@objc(EncoreClaimStateKind)
public enum EncoreClaimStateKind: Int {
    /// Draw nothing.
    case hidden   = 0
    /// The sheet's offers: `offerCount` and `logoURLs` are set.
    case gifts    = 1
    /// An open claim the sheet still lists: `reminder` is set.
    case reminder = 2
    /// Thank the user after a completed claim: `offerCount` and `logoURLs` are set.
    case thanks   = 3
}

/// `PresentedMode`: how `presentWithCompletion:` showed the look.
@objc(EncorePresentedMode)
public enum EncorePresentedMode: Int {
    /// Nothing was shown.
    case none       = 0
    case popup      = 1
    case halfSheet  = 2
    case fullScreen = 3

    internal init(_ swift: PresentedMode) {
        switch swift {
        case .popup: self = .popup
        case .halfSheet: self = .halfSheet
        case .fullScreen: self = .fullScreen
        @unknown default: self = .none
        }
    }
}
