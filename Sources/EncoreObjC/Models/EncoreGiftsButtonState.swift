import Foundation
import Encore

/// Wrapper for `GiftsButtonHostState`: your app's state for a gift. Make one with a class method.
@objc(EncoreGiftsButtonState)
public final class EncoreGiftsButtonState: NSObject {
    internal let swift: GiftsButtonHostState

    private init(_ swift: GiftsButtonHostState) {
        self.swift = swift
        super.init()
    }

    /// Not earned yet. `progress` is 0 to 1, or nil when there is no progress to show.
    @objc(lockedWithProgress:)
    public static func locked(progress: NSNumber?) -> EncoreGiftsButtonState {
        .init(.locked(progress: progress?.doubleValue))
    }

    /// Not earned yet: `completed` of `total` steps done.
    @objc(lockedCompleted:of:)
    public static func locked(completed: Int, of total: Int) -> EncoreGiftsButtonState {
        .init(.locked(completed: completed, of: total))
    }

    /// Earned: the user can open the gift.
    @objc public static var ready: EncoreGiftsButtonState { .init(.ready) }

    /// Opened already.
    @objc public static var done: EncoreGiftsButtonState { .init(.done) }
}
