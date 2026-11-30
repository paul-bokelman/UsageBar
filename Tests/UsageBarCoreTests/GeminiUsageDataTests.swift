import XCTest
@testable import UsageBarCore

/// Tests for Gemini usage parsing. Fixtures are trimmed copies of real responses
/// captured on 2026-11-30 (Google AI Pro account).
final class GeminiUsageDataTests: XCTestCase {

    // MARK: - Date parsing

    func testParsesMicrosecondTimestamps() {
        let d = GeminiDateParser.parse("2026-11-30T23:55:41.320692Z")
        XCTAssertEqual(d?.timeIntervalSince1970 ?? 0, 1_796_082_941.320, accuracy: 0.001)
    }

    func testParsesTimestampsWithoutFraction() {
        let d = GeminiDateParser.parse("2026-12-07T19:59:28Z")
        XCTAssertEqual(d?.timeIntervalSince1970, 1_796_673_568)
    }

    func testParsesShortFractionAndOffsets() {
        XCTAssertNotNil(GeminiDateParser.parse("2026-11-30T12:57:39.8-08:00"))
        XCTAssertNil(GeminiDateParser.parse(""))
        XCTAssertNil(GeminiDateParser.parse(nil))
        XCTAssertNil(GeminiDateParser.parse("not a date"))
    }

    // MARK: - Antigravity

    private let antigravityBody = """
    {"summary":{"response":{"groups":[
      {"displayName":"Gemini Models","buckets":[
        {"bucketId":"gemini-weekly","window":"weekly","resetTime":"2026-12-07T19:59:28Z","remainingFraction":0.97996664},
        {"bucketId":"gemini-5h","window":"5h","resetTime":"2026-12-01T00:59:28Z","remainingFraction":0.75}]},
      {"displayName":"Claude and GPT models","buckets":[
        {"bucketId":"3p-weekly","window":"weekly","remainingFraction":1},
        {"bucketId":"3p-5h","window":"5h","remainingFraction":1}]}
    ]}}}
    """

    func testAntigravityGroupsConvertRemainingToUsed() throws {
        let response = try JSONDecoder().decode(AntigravityQuotaSummaryResponse.self, from: Data(antigravityBody.utf8))
        XCTAssertTrue(response.hasBuckets)
        let data = response.toGeminiUsageData()

        XCTAssertEqual(data.fiveHour?.percentage ?? -1, 25, accuracy: 0.0001)
        XCTAssertEqual(data.weekly?.percentage ?? -1, 2.003336, accuracy: 0.0001)
        XCTAssertEqual(data.weekly?.resetsAt?.timeIntervalSince1970, 1_796_673_568)

        XCTAssertEqual(data.thirdPartyFiveHour?.percentage, 0)
        XCTAssertNil(data.thirdPartyFiveHour?.resetsAt)
        XCTAssertEqual(data.thirdPartyWeekly?.percentage, 0)
        XCTAssertEqual(data.maxUtilization, 25, accuracy: 0.0001)
    }

    func testAntigravityGroupOrderDoesNotMatter() throws {
        let body = """
        {"summary":{"response":{"groups":[
          {"displayName":"Claude and GPT models","buckets":[{"bucketId":"3p-5h","window":"5h","remainingFraction":0.5}]},
          {"displayName":"Gemini Models","buckets":[{"bucketId":"gemini-5h","window":"5h","remainingFraction":0.9}]}
        ]}}}
        """
        let data = try JSONDecoder().decode(AntigravityQuotaSummaryResponse.self, from: Data(body.utf8)).toGeminiUsageData()
        XCTAssertEqual(data.fiveHour?.percentage ?? -1, 10, accuracy: 0.0001)
        XCTAssertEqual(data.thirdPartyFiveHour?.percentage ?? -1, 50, accuracy: 0.0001)
        XCTAssertNil(data.weekly)
    }

    func testAntigravityEmptyResponse() throws {
        let response = try JSONDecoder().decode(AntigravityQuotaSummaryResponse.self, from: Data("{}".utf8))
        XCTAssertFalse(response.hasBuckets)
        let data = response.toGeminiUsageData()
        XCTAssertNil(data.fiveHour)
        XCTAssertNil(data.thirdPartyWeekly)
    }

    func testAntigravityCredentialParsing() throws {
        let json = #"{"token":{"access_token":"ya29.test","token_type":"Bearer","refresh_token":"1//r","expiry":"2026-11-30T12:57:39.879016-08:00","expires_in":3599},"auth_method":"consumer","id_token_email":"a@b.c"}"#
        let raw = "go-keyring-base64:" + Data(json.utf8).base64EncodedString()

        let cred = try XCTUnwrap(AntigravityStoredCredential.parse(raw))
        XCTAssertEqual(cred.accessToken, "ya29.test")
        XCTAssertEqual(cred.refreshToken, "1//r")
        XCTAssertEqual(cred.email, "a@b.c")
        XCTAssertEqual(cred.expiry?.timeIntervalSince1970 ?? 0, 1_796_072_259.879, accuracy: 0.001)
        XCTAssertFalse(cred.hasUsableAccessToken, "the fixture's expiry is in the past")

        XCTAssertNotNil(AntigravityStoredCredential.parse(json), "plain JSON is accepted too")
        XCTAssertNotNil(AntigravityStoredCredential.parse(#"{"token":{"refresh_token":"1//r"}}"#), "refresh token alone is enough")
        XCTAssertNil(AntigravityStoredCredential.parse("go-keyring-base64:!!!"))
        XCTAssertNil(AntigravityStoredCredential.parse(#"{"token":{}}"#))
    }

    // MARK: - Antigravity OAuth client discovery

    func testFindsClientsInBinaryStringTable() {
        // Go string tables run strings together with no separators
        let id = "123456789012-abcdefghijklmnopqrstuvwxyz012345.apps.googleusercontent.com"
        let secretA = "GOCSPX-" + String(repeating: "A", count: 28)
        let secretB = "GOCSPX-" + String(repeating: "b", count: 27) + "_"
        let blob = "\u{0}\u{1}xyz" + id + "https://auth.example/authorize" + secretA + "https://next"
            + "junk" + secretB + ".sandbox.googleapis.com" + "GOCSPX-short.next" + id
        let clients = AntigravityOAuthClient.candidates(in: Data(blob.utf8))

        XCTAssertEqual(AntigravityOAuthClient.clientIDs(in: Data(blob.utf8)), [id], "deduplicated")
        XCTAssertEqual(AntigravityOAuthClient.clientSecrets(in: Data(blob.utf8)), [secretA, secretB],
                       "exactly 28 characters, even when the next string starts with letters")
        XCTAssertEqual(clients.count, 2)
        XCTAssertEqual(clients.first, AntigravityOAuthClient(clientID: id, clientSecret: secretA))
    }

    func testRejectsMalformedClientIDs() {
        let blob = "x-abc.apps.googleusercontent.com 123-short.apps.googleusercontent.com"
        XCTAssertTrue(AntigravityOAuthClient.clientIDs(in: Data(blob.utf8)).isEmpty)
    }
}
