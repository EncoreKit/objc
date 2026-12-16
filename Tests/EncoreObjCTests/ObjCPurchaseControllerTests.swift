import XCTest
import Encore
@testable import EncoreObjC

@MainActor
final class ObjCPurchaseControllerTests: XCTestCase {

    private let request = PurchaseRequest(productId: "p1", placementId: "pl")

    func testSuccessReturnsTheResult() async throws {
        let controller = ObjCPurchaseController { req, finish in
            XCTAssertEqual(req.productId, "p1")
            finish(.success(.pending))
        }
        let result = try await controller.purchase(request)
        XCTAssertEqual(result, .pending)
    }

    func testFailureThrowsTheHostError() async {
        let hostError = NSError(domain: "host", code: 7)
        let controller = ObjCPurchaseController { _, finish in finish(.failure(hostError)) }
        do {
            _ = try await controller.purchase(request)
            XCTFail("expected a throw")
        } catch {
            XCTAssertEqual((error as NSError).domain, "host")
            XCTAssertEqual((error as NSError).code, 7)
        }
    }

    func testSecondCompletionIsIgnored() async throws {
        let controller = ObjCPurchaseController { _, finish in
            finish(.success(.purchased))
            finish(.failure(NSError(domain: "late", code: 1)))
        }
        let result = try await controller.purchase(request)
        XCTAssertEqual(result, .purchased)
    }

    func testDroppedCompletionResolvesAsCancelled() async throws {
        let controller = ObjCPurchaseController { _, _ in }   // never calls, never keeps the block
        let result = try await controller.purchase(request)
        XCTAssertEqual(result, .cancelled)
    }

    func testCompletionFromABackgroundThreadResumes() async throws {
        let controller = ObjCPurchaseController { _, finish in
            DispatchQueue.global().async { finish(.success(.purchased)) }
        }
        let result = try await controller.purchase(request)
        XCTAssertEqual(result, .purchased)
    }
}

/// What the Obj-C entry points hand to EncoreKit: the configure options and the
/// purchase result a host's handler reports.
@MainActor
final class EncoreClientForwardingTests: XCTestCase {

    private let request = PurchaseRequest(productId: "p1", placementId: "pl")

    func testUnlockModeReachesEncoreKitOptions() {
        XCTAssertEqual(EncoreClient.swiftOptions(EncoreOptions(logLevel: .none, unlockMode: .strict)).unlock, .strict)
        XCTAssertEqual(EncoreClient.swiftOptions(EncoreOptions(logLevel: .none, unlockMode: .optimistic)).unlock, .optimistic)
        XCTAssertEqual(EncoreClient.swiftOptions(nil).unlock, .optimistic)
    }

    func testLogLevelReachesEncoreKitOptions() {
        XCTAssertEqual(EncoreClient.swiftOptions(EncoreOptions(logLevel: .debug, unlockMode: .optimistic)).logLevel, .debug)
        XCTAssertEqual(EncoreClient.swiftOptions(nil).logLevel, Encore.LogLevel.none)
    }

    func testEveryPurchaseOutcomeReachesEncoreKit() async throws {
        let expected: [(EncorePurchaseOutcome, EncorePurchaseResult)] = [
            (.purchased, .purchased), (.cancelled, .cancelled), (.pending, .pending),
        ]
        for (outcome, swift) in expected {
            let controller = ObjCPurchaseController(EncoreClient.purchaseHandler { req, done in
                XCTAssertEqual(req.productId, "p1")
                done(outcome, nil)
            })
            let result = try await controller.purchase(request)
            XCTAssertEqual(result, swift, "\(outcome.rawValue)")
        }
    }

    func testPurchaseOutcomeErrorThrowsTheHostError() async {
        let controller = ObjCPurchaseController(EncoreClient.purchaseHandler { _, done in
            done(.purchased, NSError(domain: "host", code: 3))
        })
        do {
            _ = try await controller.purchase(request)
            XCTFail("expected a throw")
        } catch {
            XCTAssertEqual((error as NSError).domain, "host")
            XCTAssertEqual((error as NSError).code, 3)
        }
    }

    func testErrorOnlyHandlerReportsPurchasedOrThrows() async throws {
        let ok = ObjCPurchaseController(EncoreClient.purchaseHandler(errorOnly: { _, done in done(nil) }))
        let okResult = try await ok.purchase(request)
        XCTAssertEqual(okResult, .purchased)

        let failing = ObjCPurchaseController(EncoreClient.purchaseHandler(errorOnly: { _, done in
            done(NSError(domain: "host", code: 9))
        }))
        do {
            _ = try await failing.purchase(request)
            XCTFail("expected a throw")
        } catch {
            XCTAssertEqual((error as NSError).code, 9)
        }
    }
}
