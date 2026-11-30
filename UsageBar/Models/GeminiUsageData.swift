//
//  GeminiUsageData.swift
//  UsageBar
//
//  Pure data types + parsing for Google Gemini usage.
//
//  Two independent quota pools exist and are tracked separately:
//
//  1. Gemini app (gemini.google.com) — the Google AI subscription's compute-based
//     ("GXU") limits: a 5-hour window and a weekly window. Source: the web app's
//     GraphQL `UsagePageQuery` → `viewer.rpcs.getUsageInfo`, authenticated with the
//     user's Google web session.
//
//  2. Antigravity — Google's agentic IDE has its own pool (it does NOT share the
//     Gemini app's numbers), split into a "Gemini Models" group and a
//     "Claude and GPT models" group, each with 5-hour + weekly buckets. Source:
//     `aicode.googleapis.com/v1alpha/remote:getUserQuotaSummary`.
//
//  Everything here must stay free of `L.*` / Logger / UI dependencies so it can be
//  compiled into the SwiftPM test target.
//

import Foundation

// MARK: - Internal model

/// Normalized Gemini usage (app pool, optionally with the Antigravity pool attached).
nonisolated struct GeminiUsageData: Sendable, Equatable {
    /// Gemini app 5-hour window.
    let fiveHour: LimitData?
    /// Gemini app weekly window.
    let weekly: LimitData?
    /// Subscription tier as reported by Google (e.g. "TIER1" = Google AI Pro).
    let subscriptionTier: String?
    /// Whether AI-credit overage is switched on for the Gemini app.
    let usesOverageCredits: Bool

    /// Antigravity pool, when an Antigravity sign-in is available.
    var antigravity: AntigravityQuota?

    struct LimitData: Sendable, Equatable {
        /// Percentage used, 0–100.
        let percentage: Double
        /// When the window fully refreshes; nil if unknown.
        let resetsAt: Date?
    }

    init(fiveHour: LimitData?, weekly: LimitData?, subscriptionTier: String?,
         usesOverageCredits: Bool, antigravity: AntigravityQuota? = nil) {
        self.fiveHour = fiveHour
        self.weekly = weekly
        self.subscriptionTier = subscriptionTier
        self.usesOverageCredits = usesOverageCredits
        self.antigravity = antigravity
    }

    /// Human-readable plan name for a Google subscription tier code.
    static func planName(forTier tier: String?) -> String? {
        switch tier?.uppercased() {
        case "TIER1": return "Google AI Pro"
        case "TIER2": return "Google AI Ultra"
        case "HELIUM", "TIER_HELIUM": return "Google AI Plus"
        case nil, "": return nil
        default: return tier
        }
    }
}

/// Antigravity's per-group quota (each group has a 5-hour and a weekly bucket).
nonisolated struct AntigravityQuota: Sendable, Equatable {
    let gemini: Group?
    let thirdParty: Group?

    struct Group: Sendable, Equatable {
        let displayName: String
        let fiveHour: GeminiUsageData.LimitData?
        let weekly: GeminiUsageData.LimitData?
    }
}

// MARK: - Date parsing

nonisolated enum GeminiDateParser {
    /// Google returns RFC 3339 timestamps with 0, 3, or 6 fractional digits
    /// (e.g. `2026-11-30T23:55:41.320692Z`). ISO8601DateFormatter only handles
    /// exactly 3 fractional digits, so normalize first.
    static func parse(_ string: String?) -> Date? {
        guard var s = string, !s.isEmpty else { return nil }
        if let dot = s.firstIndex(of: "."),
           let zoneStart = s[dot...].firstIndex(where: { $0 == "Z" || $0 == "+" || $0 == "-" }) {
            let fraction = s[s.index(after: dot)..<zoneStart]
            let millis = String(fraction.prefix(3)).padding(toLength: 3, withPad: "0", startingAt: 0)
            s = String(s[..<dot]) + "." + millis + String(s[zoneStart...])
        }
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = withFraction.date(from: s) { return d }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: s)
    }
}

// MARK: - Gemini app response (GraphQL getUsageInfo)

/// `viewer.rpcs.getUsageInfo` from the Gemini web GraphQL `UsagePageQuery`.
nonisolated struct GeminiUsageInfoResponse: Codable, Sendable {
    let subscriptionTier: String?
    let pools: [Pool]?
    let useOverageAiCredits: Bool?

    struct Pool: Codable, Sendable {
        /// `GXU_FIVE_HOURLY` or `GXU_WEEKLY` (other values are ignored).
        let poolType: String?
        /// 0–100.
        let percentageUsed: Double?
        let gxu: Gxu?
    }

    struct Gxu: Codable, Sendable {
        let windowRefreshesAt: String?
    }

    static let fiveHourPoolType = "GXU_FIVE_HOURLY"
    static let weeklyPoolType = "GXU_WEEKLY"

    func toGeminiUsageData() -> GeminiUsageData {
        func limit(_ type: String) -> GeminiUsageData.LimitData? {
            guard let pool = pools?.first(where: { $0.poolType == type }) else { return nil }
            let pct = min(max(pool.percentageUsed ?? 0, 0), 100)
            return .init(percentage: pct, resetsAt: GeminiDateParser.parse(pool.gxu?.windowRefreshesAt))
        }
        return GeminiUsageData(
            fiveHour: limit(Self.fiveHourPoolType),
            weekly: limit(Self.weeklyPoolType),
            subscriptionTier: subscriptionTier,
            usesOverageCredits: useOverageAiCredits ?? false
        )
    }

    /// Extracts `getUsageInfo` from a raw GraphQL response body.
    ///
    /// The endpoint returns a JSON array of results (`[{"data": {...}}]`), but a plain
    /// object is accepted too. Returns nil when the payload has no usage info
    /// (e.g. a different query, or a GraphQL error).
    static func extract(fromGraphQLBody data: Data) -> GeminiUsageInfoResponse? {
        guard let root = try? JSONSerialization.jsonObject(with: data) else { return nil }
        let results: [Any] = (root as? [Any]) ?? [root]
        for case let result as [String: Any] in results {
            guard let payload = result["data"] as? [String: Any],
                  let viewer = payload["viewer"] as? [String: Any],
                  let rpcs = viewer["rpcs"] as? [String: Any],
                  let info = rpcs["getUsageInfo"],
                  !(info is NSNull),
                  let infoData = try? JSONSerialization.data(withJSONObject: info),
                  let decoded = try? JSONDecoder().decode(GeminiUsageInfoResponse.self, from: infoData)
            else { continue }
            return decoded
        }
        return nil
    }
}

// MARK: - Antigravity response (aicode getUserQuotaSummary)

/// `GET aicode.googleapis.com/v1alpha/remote:getUserQuotaSummary` response.
nonisolated struct AntigravityQuotaSummaryResponse: Codable, Sendable {
    let summary: Summary?

    struct Summary: Codable, Sendable {
        let response: Body?
    }

    struct Body: Codable, Sendable {
        let groups: [Group]?
    }

    struct Group: Codable, Sendable {
        let displayName: String?
        let buckets: [Bucket]?
    }

    struct Bucket: Codable, Sendable {
        /// e.g. `gemini-5h`, `gemini-weekly`, `3p-5h`, `3p-weekly`.
        let bucketId: String?
        /// `5h` or `weekly`.
        let window: String?
        /// 0–1, fraction REMAINING (not used).
        let remainingFraction: Double?
        let resetTime: String?
    }

    func toAntigravityQuota() -> AntigravityQuota {
        let groups = summary?.response?.groups ?? []

        func convert(_ group: Group) -> AntigravityQuota.Group {
            func limit(_ window: String) -> GeminiUsageData.LimitData? {
                guard let bucket = group.buckets?.first(where: { $0.window == window }) else { return nil }
                let remaining = min(max(bucket.remainingFraction ?? 1, 0), 1)
                return .init(percentage: (1 - remaining) * 100,
                             resetsAt: GeminiDateParser.parse(bucket.resetTime))
            }
            return .init(displayName: group.displayName ?? "",
                         fiveHour: limit("5h"),
                         weekly: limit("weekly"))
        }

        func isGemini(_ g: Group) -> Bool {
            (g.buckets ?? []).contains { $0.bucketId?.hasPrefix("gemini") == true }
                || g.displayName?.localizedCaseInsensitiveContains("gemini") == true
        }

        let gemini = groups.first(where: isGemini).map(convert)
        let thirdParty = groups.first(where: { !isGemini($0) }).map(convert)
        return AntigravityQuota(gemini: gemini, thirdParty: thirdParty)
    }
}

// MARK: - Antigravity credential (as stored by Antigravity in the login keychain)

/// Antigravity stores its Google OAuth token via go-keyring:
/// service `gemini`, account `antigravity`, value `go-keyring-base64:<base64 JSON>`.
nonisolated struct AntigravityStoredCredential: Sendable {
    let accessToken: String
    let expiry: Date?
    let email: String?

    var isExpired: Bool {
        guard let expiry else { return false }
        return expiry.timeIntervalSinceNow < 60
    }

    static let keychainService = "gemini"
    static let keychainAccount = "antigravity"
    private static let base64Prefix = "go-keyring-base64:"

    static func parse(_ raw: String) -> AntigravityStoredCredential? {
        var payload = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if payload.hasPrefix(base64Prefix) {
            guard let decoded = Data(base64Encoded: String(payload.dropFirst(base64Prefix.count))),
                  let text = String(data: decoded, encoding: .utf8) else { return nil }
            payload = text
        }
        guard let obj = (try? JSONSerialization.jsonObject(with: Data(payload.utf8))) as? [String: Any],
              let token = obj["token"] as? [String: Any],
              let access = token["access_token"] as? String, !access.isEmpty
        else { return nil }
        return AntigravityStoredCredential(
            accessToken: access,
            expiry: GeminiDateParser.parse(token["expiry"] as? String),
            email: obj["id_token_email"] as? String
        )
    }
}

// MARK: - Formatting bridge

extension GeminiUsageData.LimitData {
    /// Converts to `UsageData.LimitData` to reuse its formatting (countdowns, reset times).
    func asUsageLimitData() -> UsageData.LimitData {
        UsageData.LimitData(percentage: percentage, resetsAt: resetsAt)
    }
}

extension GeminiUsageData {
    /// The higher of the two windows, used for smart refresh pacing.
    var maxUtilization: Double {
        max(fiveHour?.percentage ?? 0, weekly?.percentage ?? 0)
    }
}
