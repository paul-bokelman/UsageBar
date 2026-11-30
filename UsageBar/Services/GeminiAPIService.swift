//
//  GeminiAPIService.swift
//  UsageBar
//
//  Reads Gemini usage from Antigravity's quota summary.
//
//  Google has no public usage API, and the Gemini web app can't be signed in to
//  reliably from an embedded browser. Antigravity (Google's agentic IDE) already
//  holds a Google sign-in in the login keychain and shows its quota from:
//
//      GET https://aicode.googleapis.com/v1alpha/remote:getUserQuotaSummary
//      Authorization: Bearer <access token>, User-Agent: antigravity/<version> …
//
//  UsageBar does the same:
//  1. Reads Antigravity's keychain item (service `gemini`, account `antigravity`).
//     macOS asks the user once whether UsageBar may read it.
//  2. Uses the stored access token while it is valid. Antigravity refreshes in
//     memory and rarely writes back, so usually UsageBar refreshes it itself with
//     the stored refresh token and Antigravity's own OAuth client, read from the
//     installed app. Google doesn't rotate these refresh tokens, so this never
//     signs Antigravity out. Nothing is written back to Antigravity's item.
//  3. Calls the quota endpoint.
//

import AppKit
import Foundation
import Security

/// Gemini-specific fetch failures.
enum GeminiFetchError: LocalizedError, Equatable {
    /// Antigravity isn't installed or isn't signed in, or Google rejected its sign-in.
    case signedOut
    /// Signed in, but the quota couldn't be read (no quota returned, or Antigravity changed).
    case usageUnavailable

    var errorDescription: String? {
        switch self {
        case .signedOut: return L.Usage.geminiSignedOut
        case .usageUnavailable: return L.Usage.geminiUnavailable
        }
    }
}

@MainActor
final class GeminiAPIService {

    static let shared = GeminiAPIService()

    static let quotaURL = URL(string: "https://aicode.googleapis.com/v1alpha/remote:getUserQuotaSummary")!
    static let tokenURL = URL(string: "https://oauth2.googleapis.com/token")!
    static let antigravityBundleID = "com.google.antigravity"

    /// UserDefaults flag: the user removed the Gemini account, so don't reconnect on launch.
    static let autoConnectDisabledKey = "geminiAutoConnectDisabled"

    // MARK: - State

    private var credential: AntigravityStoredCredential?
    private var accessToken: String?
    private var accessTokenExpiry: Date?
    private var client: AntigravityOAuthClient?
    private var inFlight: Task<Result<GeminiUsageData, Error>, Never>?

    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        config.httpCookieStorage = nil
        return URLSession(configuration: config)
    }()

    private init() {}

    // MARK: - Antigravity install

    static var antigravityAppURL: URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: antigravityBundleID)
            ?? {
                let fallback = URL(fileURLWithPath: "/Applications/Antigravity.app")
                return FileManager.default.fileExists(atPath: fallback.path) ? fallback : nil
            }()
    }

    static var antigravityVersion: String {
        guard let url = antigravityAppURL,
              let version = Bundle(url: url)?.infoDictionary?["CFBundleShortVersionString"] as? String
        else { return "2.36.0" }
        return version
    }

    /// Antigravity's server rejects requests whose User-Agent doesn't start with `antigravity`.
    static var userAgent: String {
        #if arch(arm64)
        let arch = "arm64"
        #else
        let arch = "amd64"
        #endif
        return "antigravity/\(antigravityVersion) darwin/\(arch)"
    }

    /// Whether Antigravity's keychain item exists. Reads attributes only, so macOS doesn't prompt.
    nonisolated static func antigravityCredentialExists() -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: AntigravityStoredCredential.keychainService,
            kSecAttrAccount as String: AntigravityStoredCredential.keychainAccount,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        return SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess
    }

    /// Reads Antigravity's keychain item. The first read makes macOS ask the user for access.
    nonisolated static func readAntigravityCredential() -> AntigravityStoredCredential? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: AntigravityStoredCredential.keychainService,
            kSecAttrAccount as String: AntigravityStoredCredential.keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess,
              let data = result as? Data,
              let raw = String(data: data, encoding: .utf8) else {
            if status != errSecItemNotFound {
                AppLog.warning(.keychain, "Reading Antigravity's keychain item failed, OSStatus \(status)")
            }
            return nil
        }
        return AntigravityStoredCredential.parse(raw)
    }

    // MARK: - Public API

    /// Fetches Gemini usage. Completion is always called on the main thread.
    func fetchUsage(completion: @escaping (Result<GeminiUsageData, Error>) -> Void) {
        Task { @MainActor in
            completion(await fetchUsageResult())
        }
    }

    /// Async variant used by DataRefreshManager. Concurrent callers share one fetch.
    func fetchUsageResult() async -> Result<GeminiUsageData, Error> {
        #if DEBUG
        if UserSettings.shared.debugModeEnabled {
            return .success(Self.mockData())
        }
        #endif
        guard UserSettings.shared.hasValidGeminiCredentials else {
            return .failure(UsageError.noCredentials)
        }
        return await sharedFetch()
    }

    /// Connects to Antigravity's sign-in: reads it, checks the quota can be fetched, and
    /// stores the Gemini account. Used by Settings and by the automatic connect on launch.
    func connect() async -> Result<Account, Error> {
        resetSession()
        switch await sharedFetch() {
        case .failure(let error):
            return .failure(error)
        case .success:
            let email = credential?.email ?? ""
            let account = Account(
                sessionKey: "antigravity",
                organizationId: email.isEmpty ? "antigravity" : email,
                organizationName: email.isEmpty ? "Antigravity" : email,
                provider: .gemini
            )
            UserDefaults.standard.removeObject(forKey: Self.autoConnectDisabledKey)
            let stored = UserSettings.shared.setGeminiAccount(account)
            AppLog.event(.auth, "Gemini connected through Antigravity")
            return .success(stored)
        }
    }

    /// Connect from a button: on failure, explain and offer to open Antigravity.
    func connectInteractively(onConnected: ((Account) -> Void)? = nil) {
        Task { @MainActor in
            switch await self.connect() {
            case .success(let account):
                onConnected?(account)
            case .failure(let error):
                let alert = NSAlert()
                alert.alertStyle = .warning
                alert.messageText = L.Account.geminiConnectFailedTitle
                alert.informativeText = error.localizedDescription
                alert.addButton(withTitle: L.Usage.geminiRelogin)
                alert.addButton(withTitle: L.Account.cancel)
                NSApp.activate(ignoringOtherApps: true)
                if alert.runModal() == .alertFirstButtonReturn {
                    self.openAntigravity()
                }
            }
        }
    }

    /// On launch: if Gemini isn't set up and Antigravity is signed in, connect quietly.
    func autoConnectIfNeeded() {
        guard UserSettings.shared.geminiAccounts.isEmpty,
              !UserDefaults.standard.bool(forKey: Self.autoConnectDisabledKey) else { return }
        Task { @MainActor in
            let exists = await Task.detached { Self.antigravityCredentialExists() }.value
            guard exists, UserSettings.shared.geminiAccounts.isEmpty else { return }
            AppLog.event(.auth, "Antigravity sign-in found; connecting Gemini")
            if case .failure(let error) = await self.connect() {
                AppLog.warning(.auth, "Automatic Gemini connect failed: \(error.localizedDescription)")
            }
        }
    }

    /// Opens Antigravity so the user can sign in there; Gemini usage comes from that sign-in.
    func openAntigravity() {
        resetSession()
        if let url = Self.antigravityAppURL {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        } else if let url = URL(string: "https://antigravity.google/download") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Called when the user removes the Gemini account.
    func disconnect() {
        UserDefaults.standard.set(true, forKey: Self.autoConnectDisabledKey)
        resetSession()
    }

    /// Forgets cached tokens so the next fetch re-reads Antigravity's keychain item.
    func resetSession() {
        credential = nil
        accessToken = nil
        accessTokenExpiry = nil
    }

    // MARK: - Fetch

    private func sharedFetch() async -> Result<GeminiUsageData, Error> {
        if let inFlight {
            return await inFlight.value
        }
        let task = Task { @MainActor [weak self] () -> Result<GeminiUsageData, Error> in
            guard let self else { return .failure(UsageError.requestCancelled) }
            return await self.performFetch()
        }
        inFlight = task
        let result = await task.value
        inFlight = nil
        return result
    }

    private func performFetch() async -> Result<GeminiUsageData, Error> {
        do {
            var token = try await validAccessToken()
            var (data, status) = try await requestQuota(token: token)
            if status == 401 {
                // Token revoked or Antigravity signed in again: start over from the keychain once
                AppLog.trace(.api, "Antigravity quota returned 401; re-reading the sign-in")
                resetSession()
                token = try await validAccessToken()
                (data, status) = try await requestQuota(token: token)
            }
            switch status {
            case 200:
                break
            case 401:
                throw GeminiFetchError.signedOut
            case 403, 404:
                AppLog.warning(.api, "Antigravity quota returned HTTP \(status)")
                throw GeminiFetchError.usageUnavailable
            default:
                throw UsageError.httpError(statusCode: status)
            }
            guard let response = try? JSONDecoder().decode(AntigravityQuotaSummaryResponse.self, from: data),
                  response.hasBuckets else {
                AppLog.warning(.api, "Antigravity quota response had no buckets")
                throw GeminiFetchError.usageUnavailable
            }
            return .success(response.toGeminiUsageData())
        } catch {
            return .failure(error)
        }
    }

    private func requestQuota(token: String) async throws -> (Data, Int) {
        var request = URLRequest(url: Self.quotaURL)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        do {
            let (data, response) = try await session.data(for: request)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch {
            throw UsageError.networkError
        }
    }

    // MARK: - Tokens

    private func validAccessToken() async throws -> String {
        if let accessToken, let accessTokenExpiry, accessTokenExpiry.timeIntervalSinceNow > 60 {
            return accessToken
        }
        if credential == nil {
            credential = await Task.detached { Self.readAntigravityCredential() }.value
        }
        guard let credential else {
            AppLog.warning(.auth, "No Antigravity sign-in in the keychain")
            throw GeminiFetchError.signedOut
        }
        if credential.hasUsableAccessToken, let stored = credential.accessToken {
            accessToken = stored
            accessTokenExpiry = credential.expiry
            return stored
        }
        guard let refreshToken = credential.refreshToken else { throw GeminiFetchError.signedOut }
        return try await refresh(refreshToken)
    }

    private func refresh(_ refreshToken: String) async throws -> String {
        let candidates: [AntigravityOAuthClient]
        if let client {
            candidates = [client]
        } else {
            candidates = await Self.discoverClients()
        }
        guard !candidates.isEmpty else {
            AppLog.warning(.auth, "Antigravity's OAuth client wasn't found; is Antigravity installed?")
            throw GeminiFetchError.usageUnavailable
        }

        for candidate in candidates {
            var request = URLRequest(url: Self.tokenURL)
            request.httpMethod = "POST"
            request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            var form = URLComponents()
            form.queryItems = [
                URLQueryItem(name: "client_id", value: candidate.clientID),
                URLQueryItem(name: "client_secret", value: candidate.clientSecret),
                URLQueryItem(name: "refresh_token", value: refreshToken),
                URLQueryItem(name: "grant_type", value: "refresh_token")
            ]
            // URLComponents leaves "+" unescaped, which form decoding reads as a space
            request.httpBody = form.percentEncodedQuery?
                .replacingOccurrences(of: "+", with: "%2B")
                .data(using: .utf8)

            let data: Data
            let status: Int
            do {
                let (body, response) = try await session.data(for: request)
                data = body
                status = (response as? HTTPURLResponse)?.statusCode ?? 0
            } catch {
                throw UsageError.networkError
            }

            let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            if status == 200, let token = json?["access_token"] as? String {
                let expiresIn = (json?["expires_in"] as? NSNumber)?.doubleValue ?? 3600
                client = candidate
                accessToken = token
                accessTokenExpiry = Date().addingTimeInterval(expiresIn)
                AppLog.trace(.auth, "Antigravity access token refreshed")
                return token
            }
            let code = json?["error"] as? String ?? "HTTP \(status)"
            if code == "invalid_grant" {
                // The refresh token itself is dead: Antigravity was signed out
                AppLog.warning(.auth, "Antigravity sign-in was rejected (invalid_grant)")
                client = candidate
                throw GeminiFetchError.signedOut
            }
            // invalid_client / unauthorized_client: not the client that issued this token; try the next
        }
        client = nil
        AppLog.warning(.auth, "None of Antigravity's \(candidates.count) OAuth client pairings were accepted")
        throw GeminiFetchError.usageUnavailable
    }

    /// Reads Antigravity's OAuth client(s) from its language server binary.
    private static func discoverClients() async -> [AntigravityOAuthClient] {
        guard let appURL = antigravityAppURL else { return [] }
        let binary = appURL.appendingPathComponent("Contents/Resources/bin/language_server")
        return await Task.detached(priority: .utility) {
            guard let data = try? Data(contentsOf: binary, options: .alwaysMapped) else { return [] }
            return AntigravityOAuthClient.candidates(in: data)
        }.value
    }

    // MARK: - Mock

    #if DEBUG
    static func mockData() -> GeminiUsageData {
        let settings = UserSettings.shared
        return GeminiUsageData(
            fiveHour: .init(percentage: settings.debugCodexPrimaryPercentage, resetsAt: Date().addingTimeInterval(2.5 * 3600)),
            weekly: .init(percentage: settings.debugCodexSecondaryPercentage, resetsAt: Date().addingTimeInterval(3.2 * 86400)),
            thirdPartyFiveHour: .init(percentage: 12, resetsAt: Date().addingTimeInterval(1.5 * 3600)),
            thirdPartyWeekly: .init(percentage: 4, resetsAt: Date().addingTimeInterval(5 * 86400))
        )
    }
    #endif
}

// MARK: - UsageProvider

extension GeminiAPIService: UsageProvider {
    var providerType: ProviderType { .gemini }

    func cancelAllRequests() {
        // Fetches are single-flight and short; nothing to cancel eagerly.
    }
}
