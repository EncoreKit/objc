import XCTest
@testable import EncoreObjC

final class EncorePlacementBuilderTests: XCTestCase {

    func testUseCaseDefaultsToNil() {
        XCTAssertNil(EncorePlacementBuilder(id: "p").currentUseCase)
    }

    func testUseCaseIsStoredAndChains() {
        let builder = EncorePlacementBuilder(id: "p")
        XCTAssertTrue(builder.useCase(.rewardUsers) === builder)
        XCTAssertEqual(builder.currentUseCase, .rewardUsers)
    }

    /// Writes and reads the use case from many threads at once. Under the Thread
    /// Sanitizer an unsynchronized setting is reported as a data race; without it,
    /// the value read must still always be one of the values written.
    func testConcurrentUseCaseWritesAndReadsAreSafe() {
        let builder = EncorePlacementBuilder(id: "p")
        DispatchQueue.concurrentPerform(iterations: 10_000) { i in
            if i.isMultiple(of: 2) {
                builder.useCase(i.isMultiple(of: 4) ? .reduceChurn : .rewardUsers)
            } else {
                let value = builder.currentUseCase
                XCTAssertTrue(value == nil || value == .reduceChurn || value == .rewardUsers)
            }
        }
        builder.useCase(.rewardUsers)
        XCTAssertEqual(builder.currentUseCase, .rewardUsers)
    }
}
