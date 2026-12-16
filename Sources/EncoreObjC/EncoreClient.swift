import Foundation
import Encore

/// Objective-C facade for `Encore.shared`. Obj-C class name: `EncoreClient`.
///
/// Every method is safe to call from any thread: the work runs on the main
/// thread (EncoreKit's facade is main-actor isolated) and every completion is
/// delivered on the main thread.
///
/// Usage in Obj-C:
/// ```objc
/// [[EncoreClient shared] configureWithApiKey:@"pk_live_…" options:nil];
/// [[EncoreClient shared] identifyWithUserId:@"u_1" attributes:nil];
/// [[[EncoreClient shared] placement:@"paywall"]
///     showWithCompletion:^(EncorePresentationResult *r, NSError *e) { ... }];
/// ```
@objc(EncoreClient)
public final class EncoreClient: NSObject {

    @objc public static let shared = EncoreClient()
    private override init() { super.init() }

    /// The key and options of the first `configure` call, so a purchase handler
    /// registered afterwards can be handed to EncoreKit (which takes it at configure).
    /// Main thread only.
    private var configuredApiKey: String?
    private var configuredOptions = Encore.Options()
    private var purchaseController: ObjCPurchaseController?

    // MARK: - Device support

    /// Whether this device can present Encore offers (iOS 17 and later). Below
    /// that, `show` completes at once with `EncoreNotGrantedReasonUnsupportedOS`.
    @objc public static var isSupported: Bool { Encore.isSupported }

    // MARK: - Configuration

    /// Configures the SDK. Call once, early. Later calls are ignored by EncoreKit.
    @objc public func configure(apiKey: String, options: EncoreOptions?) {
        let swiftOptions = Self.swiftOptions(options)
        onMain {
            if self.configuredApiKey == nil, !apiKey.isEmpty {
                self.configuredApiKey = apiKey
                self.configuredOptions = swiftOptions
            }
            Encore.shared.configure(apiKey: apiKey,
                                    purchaseController: self.purchaseController,
                                    options: swiftOptions)
        }
    }

    /// The options handed to EncoreKit for `options` (nil = defaults).
    internal static func swiftOptions(_ options: EncoreOptions?) -> Encore.Options {
        Encore.Options(
            logLevel: options?.logLevel.swift ?? .none,
            unlock: options?.unlockMode.swift ?? .optimistic
        )
    }

    /// The unlock mode of the configure call EncoreKit kept (the first one).
    /// Optimistic before configure. Main thread only.
    @MainActor
    internal var configuredUnlockMode: UnlockMode { configuredOptions.unlock }

    // MARK: - Identity

    @objc public func identify(userId: String, attributes: EncoreUserAttributes?) {
        let swiftAttributes = attributes?.swift
        onMain { Encore.shared.identify(userId: userId, attributes: swiftAttributes) }
    }

    @objc public func setUserAttributes(_ attributes: EncoreUserAttributes) {
        let swiftAttributes = attributes.swift
        onMain { Encore.shared.setUserAttributes(swiftAttributes) }
    }

    @objc public func reset() {
        onMain { Encore.shared.reset() }
    }

    // MARK: - Placements

    /// Returns a builder for the placement `id` (`nil` for an unlabeled placement).
    @objc public func placement(_ id: String?) -> EncorePlacementBuilder {
        EncorePlacementBuilder(id: id)
    }

    // MARK: - Entitlements

    /// Obj-C: `-isActive:scope:completion:`. Completion fires on the main thread.
    @objc public func isActive(_ entitlement: EncoreEntitlement,
                               scope: EncoreEntitlementScope,
                               completion: @escaping (Bool) -> Void) {
        let swiftEntitlement = entitlement.swift
        let swiftScope = scope.swift
        Task { @MainActor in
            let result = await Encore.shared.isActive(swiftEntitlement, in: swiftScope)
            completion(result)
        }
    }

    /// Obj-C: `-revokeEntitlementsWithCompletion:`. Completion fires on the main
    /// thread with a non-nil `NSError` on failure, or `nil` on success.
    @objc public func revokeEntitlements(completion: @escaping (NSError?) -> Void) {
        Task { @MainActor in
            do {
                try await Encore.shared.revokeEntitlements()
                completion(nil)
            } catch {
                completion(bridgedNSError(error))
            }
        }
    }

    // MARK: - Purchase Handler

    /// Registers a purchase handler, for apps that sell a product through Encore offers.
    /// Without one, EncoreKit never attempts a purchase.
    ///
    /// The block runs on the main thread with the request and a completion block.
    /// Call the completion once: `nil` when the purchase went through, or an
    /// `NSError` when it failed. Use `-onPurchaseRequestWithResult:` to also
    /// report a cancelled or pending purchase. Later calls are ignored; a block
    /// released without being called counts as a cancelled purchase. The last
    /// registered handler (of either form) is the one used.
    ///
    /// ```objc
    /// [[EncoreClient shared] onPurchaseRequest:^(EncorePurchaseRequest *req,
    ///                                            void (^done)(NSError *)) {
    ///     // do the purchase, then:
    ///     done(nil);
    /// }];
    /// ```
    @objc public func onPurchaseRequest(
        _ handler: @escaping (EncorePurchaseRequest,
                              @escaping (NSError?) -> Void) -> Void
    ) {
        register(Self.purchaseHandler(errorOnly: handler))
    }

    /// Registers a purchase handler that reports the purchase result.
    ///
    /// Call the completion once with the result, and a non-nil `NSError` only when
    /// the purchase failed (the result is then ignored).
    @objc public func onPurchaseRequestWithResult(
        _ handler: @escaping (EncorePurchaseRequest,
                              @escaping (EncorePurchaseOutcome, NSError?) -> Void) -> Void
    ) {
        register(Self.purchaseHandler(handler))
    }

    /// Adapts an error-only Obj-C purchase block: nil = purchased, an error = throws.
    internal static func purchaseHandler(
        errorOnly handler: @escaping (EncorePurchaseRequest, @escaping (NSError?) -> Void) -> Void
    ) -> ObjCPurchaseController.Handler {
        { request, finish in
            handler(request) { error in
                finish(error.map { .failure($0) } ?? .success(.purchased))
            }
        }
    }

    /// Adapts a result-reporting Obj-C purchase block: the outcome, or an error = throws.
    internal static func purchaseHandler(
        _ handler: @escaping (EncorePurchaseRequest, @escaping (EncorePurchaseOutcome, NSError?) -> Void) -> Void
    ) -> ObjCPurchaseController.Handler {
        { request, finish in
            handler(request) { result, error in
                finish(error.map { .failure($0) } ?? .success(result.swift))
            }
        }
    }

    /// EncoreKit takes the purchase controller at `configure`. Before configure it
    /// is held for that call; after it, configure is called again with the first
    /// key and options, which EncoreKit treats as a controller registration only.
    private func register(_ handler: @escaping ObjCPurchaseController.Handler) {
        onMain {
            let controller = ObjCPurchaseController(handler)
            self.purchaseController = controller
            guard let apiKey = self.configuredApiKey else { return }
            Encore.shared.configure(apiKey: apiKey,
                                    purchaseController: controller,
                                    options: self.configuredOptions)
        }
    }
}

// MARK: - Purchase controller adapter

/// Adapts an Obj-C purchase block to `EncorePurchaseController`.
@MainActor
final class ObjCPurchaseController: EncorePurchaseController {
    /// Calls `finish` with the purchase result, or the host's error when the purchase failed.
    typealias Handler = (EncorePurchaseRequest,
                         @escaping (Result<EncorePurchaseResult, NSError>) -> Void) -> Void

    private let handler: Handler

    init(_ handler: @escaping Handler) {
        self.handler = handler
    }

    func purchase(_ request: PurchaseRequest) async throws -> EncorePurchaseResult {
        let wrapped = EncorePurchaseRequest(request)
        return try await withCheckedThrowingContinuation { continuation in
            // The host may call the completion more than once, or from any thread.
            // Only the first call resumes: a second resume would trap.
            let once = ResumeOnce(continuation)
            handler(wrapped) { once.resume(with: $0) }
        }
    }
}

/// Resumes the purchase continuation at most once, from any thread. If the host
/// releases the completion block without calling it, the purchase resolves as
/// cancelled instead of leaving EncoreKit's purchase flow waiting forever.
final class ResumeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<EncorePurchaseResult, Error>?

    init(_ continuation: CheckedContinuation<EncorePurchaseResult, Error>) {
        self.continuation = continuation
    }

    deinit {
        continuation?.resume(returning: .cancelled)
    }

    func resume(with result: Result<EncorePurchaseResult, NSError>) {
        take()?.resume(with: result.mapError { $0 as Error })
    }

    private func take() -> CheckedContinuation<EncorePurchaseResult, Error>? {
        lock.lock()
        defer { lock.unlock() }
        let c = continuation
        continuation = nil
        return c
    }
}

// MARK: - Main thread

/// Runs `work` on the main actor: inline when already on the main thread, else hops.
internal func onMain(_ work: @escaping @MainActor () -> Void) {
    if Thread.isMainThread {
        MainActor.assumeIsolated { work() }
    } else {
        Task { @MainActor in work() }
    }
}
