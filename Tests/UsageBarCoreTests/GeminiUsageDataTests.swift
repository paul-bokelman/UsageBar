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

    // MARK: - Gemini app (GraphQL getUsageInfo)

    private let graphQLBody = """
    [{
      "data": {
        "viewer": {
          "status": {"featureGates": {"canSeeUsageLimits": true}},
          "rpcs": {
            "getUsageInfo": {
              "subscriptionTier": "TIER1",
              "pools": [
                {"poolType": "GXU_FIVE_HOURLY", "percentageUsed": 12.5,
                 "gxu": {"windowRefreshesAt": "2026-11-30T23:55:41.320692Z"}},
                {"poolType": "GXU_WEEKLY", "percentageUsed": 3.0,
                 "gxu": {"windowRefreshesAt": "2026-12-01T18:55:41.320852Z"}}
              ],
              "advancedSettings": null,
              "useOverageAiCredits": false
            },
            "id": "x"
          }
        }
      }
    }]
    """

    func testExtractsUsageInfoFromGraphQLArray() throws {
        let info = try XCTUnwrap(GeminiUsageInfoResponse.extract(fromGraphQLBody: Data(graphQLBody.utf8)))
        let data = info.toGeminiUsageData()

        XCTAssertEqual(data.fiveHour?.percentage, 12.5)
        XCTAssertEqual(data.weekly?.percentage, 3.0)
        XCTAssertEqual(data.fiveHour?.resetsAt?.timeIntervalSince1970 ?? 0, 1_796_082_941.32, accuracy: 0.01)
        XCTAssertEqual(data.subscriptionTier, "TIER1")
        XCTAssertFalse(data.usesOverageCredits)
        XCTAssertNil(data.antigravity)
    }

    func testExtractAcceptsPlainObject() {
        let body = #"{"data":{"viewer":{"rpcs":{"getUsageInfo":{"pools":[]}}}}}"#
        XCTAssertNotNil(GeminiUsageInfoResponse.extract(fromGraphQLBody: Data(body.utf8)))
    }

    func testExtractReturnsNilForErrorsAndOtherQueries() {
        let error = #"[{"data":null,"errors":[{"message":"no value for non-null variable $g1Request"}]}]"#
        XCTAssertNil(GeminiUsageInfoResponse.extract(fromGraphQLBody: Data(error.utf8)))
        let other = #"[{"data":{"viewer":{"status":{"featureGates":{}}}}}]"#
        XCTAssertNil(GeminiUsageInfoResponse.extract(fromGraphQLBody: Data(other.utf8)))
        let nullInfo = #"[{"data":{"viewer":{"rpcs":{"getUsageInfo":null}}}}]"#
        XCTAssertNil(GeminiUsageInfoResponse.extract(fromGraphQLBody: Data(nullInfo.utf8)))
        XCTAssertNil(GeminiUsageInfoResponse.extract(fromGraphQLBody: Data("garbage".utf8)))
    }

    func testMissingPoolsAndClamping() throws {
        let body = #"{"data":{"viewer":{"rpcs":{"getUsageInfo":{"pools":[{"poolType":"GXU_WEEKLY","percentageUsed":140}]}}}}}"#
        let data = try XCTUnwrap(GeminiUsageInfoResponse.extract(fromGraphQLBody: Data(body.utf8))).toGeminiUsageData()
        XCTAssertNil(data.fiveHour)
        XCTAssertEqual(data.weekly?.percentage, 100)
        XCTAssertNil(data.weekly?.resetsAt)
    }

    func testPlanNames() {
        XCTAssertEqual(GeminiUsageData.planName(forTier: "TIER1"), "Google AI Pro")
        XCTAssertEqual(GeminiUsageData.planName(forTier: "tier2"), "Google AI Ultra")
        XCTAssertNil(GeminiUsageData.planName(forTier: nil))
        XCTAssertEqual(GeminiUsageData.planName(forTier: "SOMETHING_NEW"), "SOMETHING_NEW")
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
        let quota = try JSONDecoder().decode(AntigravityQuotaSummaryResponse.self, from: Data(antigravityBody.utf8))
            .toAntigravityQuota()

        XCTAssertEqual(quota.gemini?.displayName, "Gemini Models")
        XCTAssertEqual(quota.gemini?.fiveHour?.percentage ?? -1, 25, accuracy: 0.0001)
        XCTAssertEqual(quota.gemini?.weekly?.percentage ?? -1, 2.003336, accuracy: 0.0001)
        XCTAssertEqual(quota.gemini?.weekly?.resetsAt?.timeIntervalSince1970, 1_796_673_568)

        XCTAssertEqual(quota.thirdParty?.displayName, "Claude and GPT models")
        XCTAssertEqual(quota.thirdParty?.fiveHour?.percentage, 0)
        XCTAssertNil(quota.thirdParty?.fiveHour?.resetsAt)
    }

    func testAntigravityEmptyResponse() throws {
        let quota = try JSONDecoder().decode(AntigravityQuotaSummaryResponse.self, from: Data("{}".utf8))
            .toAntigravityQuota()
        XCTAssertNil(quota.gemini)
        XCTAssertNil(quota.thirdParty)
    }

    func testAntigravityCredentialParsing() throws {
        let json = #"{"token":{"access_token":"ya29.test","token_type":"Bearer","refresh_token":"1//r","expiry":"2026-11-30T12:57:39.879016-08:00","expires_in":3599},"auth_method":"consumer","id_token_email":"a@b.c"}"#
        let raw = "go-keyring-base64:" + Data(json.utf8).base64EncodedString()

        let cred = try XCTUnwrap(AntigravityStoredCredential.parse(raw))
        XCTAssertEqual(cred.accessToken, "ya29.test")
        XCTAssertEqual(cred.email, "a@b.c")
        XCTAssertEqual(cred.expiry?.timeIntervalSince1970 ?? 0, 1_796_072_259.879, accuracy: 0.001)

        XCTAssertNotNil(AntigravityStoredCredential.parse(json), "plain JSON is accepted too")
        XCTAssertNil(AntigravityStoredCredential.parse("go-keyring-base64:!!!"))
        XCTAssertNil(AntigravityStoredCredential.parse(#"{"token":{}}"#))
    }
}
