import XCTest
@testable import UsageBarCore

final class RingPairingTests: XCTestCase {
    private let pairs: [(outer: String, inner: String)] = [("5h", "7d"), ("ag5", "agw")]

    func testPairMergesIntoOneSlotAtFirstPosition() {
        let slots = RingPairing.slots(["opus", "7d", "5h", "extra"], pairs: pairs)
        XCTAssertEqual(slots, [.single("opus"), .pair(outer: "5h", inner: "7d"), .single("extra")])
    }

    func testHalfAPairStaysSingle() {
        XCTAssertEqual(RingPairing.slots(["5h", "opus"], pairs: pairs), [.single("5h"), .single("opus")])
        XCTAssertFalse(RingPairing.canMerge(["5h", "opus"], pairs: pairs))
    }

    func testTwoPairsBothMerge() {
        let slots = RingPairing.slots(["5h", "7d", "ag5", "agw"], pairs: pairs)
        XCTAssertEqual(slots, [.pair(outer: "5h", inner: "7d"), .pair(outer: "ag5", inner: "agw")])
        XCTAssertTrue(RingPairing.canMerge(["ag5", "agw"], pairs: pairs))
    }

    func testEmpty() {
        XCTAssertEqual(RingPairing.slots([String](), pairs: pairs), [])
    }
}
