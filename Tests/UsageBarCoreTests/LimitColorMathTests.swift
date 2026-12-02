import XCTest
@testable import UsageBarCore

final class LimitColorMathTests: XCTestCase {
    func testParsesHexForms() {
        let clay = LimitColorMath.RGB(red: 217 / 255, green: 119 / 255, blue: 87 / 255)
        XCTAssertEqual(LimitColorMath.rgb(fromHex: "#D97757"), clay)
        XCTAssertEqual(LimitColorMath.rgb(fromHex: " d97757 "), clay)
        XCTAssertEqual(LimitColorMath.rgb(fromHex: "#FFF"), LimitColorMath.RGB(red: 1, green: 1, blue: 1))
    }

    func testRejectsBadHex() {
        for text in ["", "#", "#12345", "#GGGGGG", "1234567", "#12 456"] {
            XCTAssertNil(LimitColorMath.rgb(fromHex: text), text)
        }
    }

    func testHexRoundTrips() {
        for hex in ["#D97757", "#10A37F", "#000000", "#FFFFFF", "#4796E3"] {
            XCTAssertEqual(LimitColorMath.hex(from: LimitColorMath.rgb(fromHex: hex)!), hex)
        }
    }

    func testHSBRoundTrips() {
        for hex in ["#D97757", "#10A37F", "#9177C7", "#808080", "#FF0000", "#00FF00", "#0000FF"] {
            let rgb = LimitColorMath.rgb(fromHex: hex)!
            XCTAssertEqual(LimitColorMath.hex(from: LimitColorMath.fromHSB(LimitColorMath.toHSB(rgb))), hex)
        }
    }

    func testTierThresholds() {
        XCTAssertEqual(LimitColorMath.Tier(percentage: 0), .normal)
        XCTAssertEqual(LimitColorMath.Tier(percentage: 69.9), .normal)
        XCTAssertEqual(LimitColorMath.Tier(percentage: 70), .warning)
        XCTAssertEqual(LimitColorMath.Tier(percentage: 89.9), .warning)
        XCTAssertEqual(LimitColorMath.Tier(percentage: 90), .critical)
    }

    func testShadesDeepenAndKeepHue() {
        let base = LimitColorMath.rgb(fromHex: "#D97757")!
        let normal = LimitColorMath.toHSB(LimitColorMath.shade(base, tier: .normal))
        let warning = LimitColorMath.toHSB(LimitColorMath.shade(base, tier: .warning))
        let critical = LimitColorMath.toHSB(LimitColorMath.shade(base, tier: .critical))
        XCTAssertGreaterThan(normal.brightness, warning.brightness)
        XCTAssertGreaterThan(warning.brightness, critical.brightness)
        XCTAssertGreaterThanOrEqual(critical.saturation, normal.saturation)
        XCTAssertEqual(warning.hue, normal.hue, accuracy: 0.001)
        XCTAssertEqual(critical.hue, normal.hue, accuracy: 0.001)
    }
}
