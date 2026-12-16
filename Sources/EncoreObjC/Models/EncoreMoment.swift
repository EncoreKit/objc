import Foundation
import Encore

/// Wrapper for `Moment`: why your app shows Encore now. Make one with a class method,
/// for example `[EncoreMoment streak:7]`, and pass it to `-[EncorePlacementBuilder moment:]`.
@objc(EncoreMoment)
public final class EncoreMoment: NSObject {
    internal let swift: Moment

    private init(_ swift: Moment) {
        self.swift = swift
        super.init()
    }

    /// Consecutive active periods, such as a 7-day streak.
    @objc(streak:) public static func streak(_ count: Int) -> EncoreMoment { .init(.streak(count)) }

    /// Progress reached, such as a level.
    @objc(milestone:) public static func milestone(_ level: Int) -> EncoreMoment { .init(.milestone(level)) }

    /// Days since the user was last active.
    @objc(lapseDays:) public static func lapse(days: Int) -> EncoreMoment { .init(.lapse(days: days)) }

    /// Paywall exits this session.
    @objc(paywallAbandon:) public static func paywallAbandon(_ count: Int) -> EncoreMoment { .init(.paywallAbandon(count)) }

    /// A purchase amount. Nil `currency` sends the device locale's currency; else an ISO 4217 code.
    @objc(purchaseAmount:currency:)
    public static func purchase(amount: Double, currency: String?) -> EncoreMoment {
        .init(.purchase(amount: amount, currency: currency))
    }

    /// An action with no level, such as a saved photo. `count` is your own lifetime count, or nil.
    @objc(action:count:)
    public static func action(_ name: String, count: NSNumber?) -> EncoreMoment {
        .init(.action(name, count: count?.intValue))
    }

    /// Anything else, named by your app, with an optional value.
    @objc(custom:value:)
    public static func custom(_ name: String, value: NSNumber?) -> EncoreMoment {
        .init(.custom(name, value: value?.doubleValue))
    }
}
