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
