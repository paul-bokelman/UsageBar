//
//  GeminiUsageData.swift
//  UsageBar
//
//  Pure data types + parsing for Google Gemini usage.
//
//  The source is Antigravity (Google's agentic IDE). UsageBar reuses the Google
//  sign-in Antigravity keeps in the login keychain and asks the same endpoint
//  Antigravity's own quota panel uses:
//  `aicode.googleapis.com/v1alpha/remote:getUserQuotaSummary`.
//
//  The response has two groups, each with a 5-hour and a weekly bucket:
//  "Gemini Models" and "Claude and GPT models". Antigravity's pool is separate
//  from the Gemini app's (gemini.google.com/usage), so the numbers differ.
//
//  Everything here must stay free of `L.*` / Logger / UI dependencies so it can be
//  compiled into the SwiftPM test target.
//

import Foundation

// MARK: - Internal model

/// Normalized Gemini usage from Antigravity's quota summary.
nonisolated struct GeminiUsageData: Sendable, Equatable {
    /// Gemini models, 5-hour window.
    let fiveHour: LimitData?
    /// Gemini models, weekly window.
    let weekly: LimitData?
    /// Claude and GPT models inside Antigravity, 5-hour window.
    let thirdPartyFiveHour: LimitData?
    /// Claude and GPT models inside Antigravity, weekly window.
    let thirdPartyWeekly: LimitData?

    struct LimitData: Sendable, Equatable {
        /// Percentage used, 0–100.
        let percentage: Double
        /// When the window fully refreshes; nil if unknown (Google omits it for an unused window).
        let resetsAt: Date?
    }

    init(fiveHour: LimitData?, weekly: LimitData?,
         thirdPartyFiveHour: LimitData? = nil, thirdPartyWeekly: LimitData? = nil) {
        self.fiveHour = fiveHour
        self.weekly = weekly
        self.thirdPartyFiveHour = thirdPartyFiveHour
        self.thirdPartyWeekly = thirdPartyWeekly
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
        /// 0–1, fraction REMAINING.
        let remainingFraction: Double?
        let resetTime: String?
    }

    /// Whether the response carries any bucket at all.
    var hasBuckets: Bool {
        (summary?.response?.groups ?? []).contains { !($0.buckets ?? []).isEmpty }
    }

    func toGeminiUsageData() -> GeminiUsageData {
        let groups = summary?.response?.groups ?? []

        func isGemini(_ g: Group) -> Bool {
            (g.buckets ?? []).contains { $0.bucketId?.hasPrefix("gemini") == true }
                || g.displayName?.localizedCaseInsensitiveContains("gemini") == true
        }

        func limit(_ group: Group?, _ window: String) -> GeminiUsageData.LimitData? {
            guard let bucket = group?.buckets?.first(where: { $0.window == window }) else { return nil }
            let remaining = min(max(bucket.remainingFraction ?? 1, 0), 1)
            return .init(percentage: (1 - remaining) * 100,
                         resetsAt: GeminiDateParser.parse(bucket.resetTime))
        }

        let gemini = groups.first(where: isGemini)
        let thirdParty = groups.first(where: { !isGemini($0) })
        return GeminiUsageData(
            fiveHour: limit(gemini, "5h"),
            weekly: limit(gemini, "weekly"),
            thirdPartyFiveHour: limit(thirdParty, "5h"),
            thirdPartyWeekly: limit(thirdParty, "weekly")
        )
    }
}

// MARK: - Antigravity credential (as stored by Antigravity in the login keychain)

/// Antigravity stores its Google OAuth token via go-keyring:
/// service `gemini`, account `antigravity`, value `go-keyring-base64:<base64 JSON>`.
/// Antigravity refreshes the access token in memory and rarely writes it back, so the
/// stored access token is usually stale; the refresh token is what UsageBar relies on.
nonisolated struct AntigravityStoredCredential: Sendable {
    let accessToken: String?
    let refreshToken: String?
    let expiry: Date?
    let email: String?

    /// Whether the stored access token can still be used (with a minute of slack).
    var hasUsableAccessToken: Bool {
        guard let accessToken, !accessToken.isEmpty, let expiry else { return false }
        return expiry.timeIntervalSinceNow > 60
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
              let token = obj["token"] as? [String: Any] else { return nil }
        let access = (token["access_token"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        let refresh = (token["refresh_token"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        guard access != nil || refresh != nil else { return nil }
        return AntigravityStoredCredential(
            accessToken: access,
            refreshToken: refresh,
            expiry: GeminiDateParser.parse(token["expiry"] as? String),
            email: obj["id_token_email"] as? String
        )
    }
}

// MARK: - Antigravity OAuth client

/// Antigravity's Google OAuth client (installed-app client: ID + secret embedded in the app).
/// UsageBar reads them from the installed Antigravity at runtime instead of shipping them.
nonisolated struct AntigravityOAuthClient: Sendable, Equatable {
    let clientID: String
    let clientSecret: String

    /// Every (client ID, secret) pairing found in a binary. Antigravity embeds several
    /// clients; which pair issued the stored refresh token is found by trying them.
    static func candidates(in binary: Data) -> [AntigravityOAuthClient] {
        let ids = clientIDs(in: binary)
        let secrets = clientSecrets(in: binary)
        return ids.flatMap { id in secrets.map { AntigravityOAuthClient(clientID: id, clientSecret: $0) } }
    }

    private static let idSuffix = Data(".apps.googleusercontent.com".utf8)
    private static let secretPrefix = Data("GOCSPX-".utf8)
    /// Secrets are a fixed 28 characters after the prefix. The binary's string table runs them
    /// straight into the next string, so the length must be exact rather than "until a non-match".
    private static let secretBodyLength = 28

    /// `<digits>-<32 lowercase alphanumerics>.apps.googleusercontent.com`
    static func clientIDs(in binary: Data) -> [String] {
        var result: [String] = []
        forEachOccurrence(of: idSuffix, in: binary) { hit in
            // Read backwards: 32-character hash, "-", then the project number's digits.
            // Whatever precedes the number belongs to the previous string in the table.
            let hashStart = hit - 32
            guard hashStart - 1 > binary.startIndex,
                  binary[hashStart..<hit].allSatisfy({ ($0 >= 0x30 && $0 <= 0x39) || ($0 >= 0x61 && $0 <= 0x7A) }),
                  binary[hashStart - 1] == 0x2D else { return }
            var numberStart = hashStart - 1
            while numberStart > binary.startIndex, binary[numberStart - 1] >= 0x30, binary[numberStart - 1] <= 0x39 {
                numberStart -= 1
            }
            guard hashStart - 1 - numberStart >= 6,
                  let number = String(data: binary[numberStart..<(hashStart - 1)], encoding: .ascii),
                  let hash = String(data: binary[hashStart..<hit], encoding: .ascii) else { return }
            let id = "\(number)-\(hash).apps.googleusercontent.com"
            if !result.contains(id) { result.append(id) }
        }
        return result
    }

    static func clientSecrets(in binary: Data) -> [String] {
        var result: [String] = []
        forEachOccurrence(of: secretPrefix, in: binary) { hit in
            let bodyStart = hit + secretPrefix.count
            guard bodyStart + secretBodyLength <= binary.endIndex else { return }
            let body = binary[bodyStart..<(bodyStart + secretBodyLength)]
            let valid = body.allSatisfy { b in
                (b >= 0x30 && b <= 0x39) || (b >= 0x41 && b <= 0x5A) || (b >= 0x61 && b <= 0x7A) || b == 0x2D || b == 0x5F
            }
            guard valid, let text = String(data: body, encoding: .ascii) else { return }
            let secret = "GOCSPX-" + text
            if !result.contains(secret) { result.append(secret) }
        }
        return result
    }

    private static func forEachOccurrence(of needle: Data, in haystack: Data, _ body: (Data.Index) -> Void) {
        var searchStart = haystack.startIndex
        while searchStart < haystack.endIndex,
              let range = haystack.range(of: needle, in: searchStart..<haystack.endIndex) {
            body(range.lowerBound)
            searchStart = range.upperBound
        }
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
    /// The highest window, used for smart refresh pacing.
    var maxUtilization: Double {
        [fiveHour, weekly, thirdPartyFiveHour, thirdPartyWeekly]
            .compactMap { $0?.percentage }
            .max() ?? 0
    }
}
