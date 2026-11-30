//
//  ClaudeAPIService.swift
//  UsageBar
//
//  Created by f-is-h on 2025-10-15.
//  Copyright © 2025 f-is-h. All rights reserved.
//

import Foundation

/// Claude usage over OAuth: refresh_token → access_token (single-flight, rotation write-back) → /api/oauth/usage
class ClaudeAPIService {
    // MARK: - Properties

    /// 用户设置实例，用于获取认证信息
    private let settings = UserSettings.shared

    /// 共享的 URLSession 实例
    private let session: URLSession

    // MARK: - Claude OAuth 单飞 & 缓存
    //
    // Claude OAuth refresh_token 每次续期后都会轮换（旧值立即失效）。
    // 多个并发刷新调用可能用同一个 refresh_token，导致后到者触发 401。
    // 单飞合并 + 缓存都委托给 OAuthTokenCache（actor，见 Services/OAuthTokenCache.swift），
    // 用 actor 的串行化天然替代手写 NSLock + 等待者数组。
    /// Static so every fetch shares one single-flight (refresh_tokens rotate; two caches would race)
    private static let oauthTokenCache = OAuthTokenCache()
    private var oauthTokenCache: OAuthTokenCache { Self.oauthTokenCache }

    // MARK: - Initialization

    init() {
        // 配置 URLSession（响应不写进 Cache.db，见 NetworkCachePolicy.swift）
        let configuration = URLSessionConfiguration.uncached
        configuration.timeoutIntervalForRequest = 30  // 请求超时：30秒
        configuration.timeoutIntervalForResource = 60 // 资源超时：60秒

        self.session = URLSession(configuration: configuration)
    }

    // MARK: - Claude OAuth Support

    /// 判断凭据是否为 Claude OAuth refresh_token（以 "sk-ant-ort01-" 开头）
    /// 判定规则收在 `ProviderAuthPath`，诊断层与此共用同一处，避免两边脱钩
    static func isOAuthRefreshToken(_ credential: String) -> Bool {
        ProviderAuthPath.forClaude(credential: credential) == .oauth
    }

    /// 清除 OAuth access_token 缓存（账户切换时调用；401 重试路径见 fetchClaudeOAuthUsageData，
    /// 那里需要等 clear 完成后再重试，走的是 oauthTokenCache.clear() 的 await 版本）
    func clearOAuthTokenCache() {
        Task { await oauthTokenCache.clear() }
    }
    
    // MARK: - Public Methods
    
    /// Fetches Claude usage via OAuth (`/api/oauth/usage`). Completion runs on the main thread.
    func fetchUsage(completion: @escaping (Result<UsageData, Error>) -> Void) {
        guard settings.hasValidCredentials else {
            DispatchQueue.main.async { completion(.failure(UsageError.noCredentials)) }
            return
        }
        fetchOAuthUsage(completion: completion)
    }

    // MARK: - OAuth Usage Path

    /// OAuth 账户专用：用 refresh_token 换 access_token 后调用 /api/oauth/usage
    /// - Parameter retryOnUnauthorized: 收到 401 时是否清缓存后立即重试一次（强制换新 access_token）。
    ///   仿照 Codex 侧 `DataRefreshManager.fetchCodexOnly(retryOnUnauthorized:)` 的既有模式，
    ///   避免用户在下一个刷新周期到来前一直看到错误状态。
    private func fetchOAuthUsage(retryOnUnauthorized: Bool = true, completion: @escaping (Result<UsageData, Error>) -> Void) {
        let refreshToken = settings.sessionKey
        fetchOAuthAccessToken(refreshToken: refreshToken) { [weak self] result in
            guard let self else { return }
            switch result {
            case .failure(let error):
                DispatchQueue.main.async { completion(.failure(error)) }
            case .success(let accessToken):
                self.fetchClaudeOAuthUsageData(accessToken: accessToken, retryOnUnauthorized: retryOnUnauthorized, completion: completion)
            }
        }
    }

    /// 用 refresh_token 获取 access_token，带缓存 + 单飞合并（委托给 OAuthTokenCache actor）
    private func fetchOAuthAccessToken(refreshToken: String, completion: @escaping (Result<String, Error>) -> Void) {
        Task {
            do {
                let accessToken = try await oauthTokenCache.accessToken(refreshToken: refreshToken) { [weak self] token in
                    guard let self else { throw UsageError.decodingError }
                    return try await self.refreshClaudeOAuthTokens(refreshToken: token)
                }
                await MainActor.run { completion(.success(accessToken)) }
            } catch {
                await MainActor.run { completion(.failure(error)) }
            }
        }
    }

    /// 实际发起网络请求向 Claude OAuth 端点换取新 token；处理 refresh_token 轮换的静默写回。
    /// 只会在 OAuthTokenCache 判定"确实需要发起新刷新"时才被调用一次（并发调用者共享同一次结果）。
    private func refreshClaudeOAuthTokens(refreshToken: String) async throws -> OAuthTokenCache.Tokens {
        do {
            let tokens = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<ClaudeOAuthTokens, Error>) in
                ClaudeOAuthService.refresh(refreshToken: refreshToken) { result in
                    continuation.resume(with: result)
                }
            }

            // refresh_token 轮换：若响应携带新值则静默写回账户。
            // 用 refreshToken（发起本次刷新时的旧值）反查账号，而不是写「当前选中账号」——
            // 这段 await 期间用户可能已经切走，按「当前」写会把本账号的新 token 覆盖到别人头上。
            let newRefresh = tokens.refreshToken.isEmpty ? refreshToken : tokens.refreshToken
            if newRefresh != refreshToken {
                AppLog.event(.auth, "Claude OAuth refresh_token rotated; writing the new token back to the account")
                await MainActor.run {
                    UserSettings.shared.silentlyUpdateClaudeSessionToken(newRefresh, replacing: refreshToken)
                }
            }

            // expires_in 通常为 3600 秒；未给出时保守使用 30 分钟
            let expiry = tokens.expiresAt ?? Date().addingTimeInterval(30 * 60)
            return OAuthTokenCache.Tokens(accessToken: tokens.accessToken, refreshToken: newRefresh, expiresAt: expiry)
        } catch {
            AppLog.error(.auth, "Claude OAuth token refresh failed: \(error.localizedDescription)")
            throw error
        }
    }

    /// 用 access_token 调用 /api/oauth/usage，解析为 UsageData
    private func fetchClaudeOAuthUsageData(accessToken: String, retryOnUnauthorized: Bool, completion: @escaping (Result<UsageData, Error>) -> Void) {
        // Service 层统一约定：所有 completion 一律在主线程回调，调用方无需再包一层 DispatchQueue.main.async
        let complete: (Result<UsageData, Error>) -> Void = { result in
            DispatchQueue.main.async { completion(result) }
        }

        guard let url = URL(string: ClaudeOAuthConfig.usageURL) else {
            complete(.failure(UsageError.invalidURL))
            return
        }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue(ClaudeOAuthConfig.betaHeader, forHTTPHeaderField: "anthropic-beta")

        session.dataTask(with: request) { [weak self] data, response, error in
            if let error = error {
                AppLog.error(.api, "Claude OAuth usage request failed with a network error: \(error.localizedDescription)")
                complete(.failure(UsageError.fromTransportError(error)))
                return
            }
            guard let data = data else {
                complete(.failure(UsageError.noData))
                return
            }
            if let http = response as? HTTPURLResponse {
                AppLog.trace(.api, "Claude OAuth usage response received: HTTP \(http.statusCode)")
                switch http.statusCode {
                case 200...299: break
                case 401:
                    // access_token 已失效，清缓存以便下次用 refresh_token 重新换取，
                    // 避免在 5 分钟缓存窗口内反复用坏 token 触发 401。
                    // 用 Task 顺序 await 清缓存再重试，避免 clear 与重试的缓存读取产生竞态
                    // （二者都要进 actor，若各开一个 Task 无法保证 clear 先于重试执行）。
                    if retryOnUnauthorized {
                        AppLog.event(.auth, "Claude OAuth usage returned 401; clearing the cached access token and retrying once with the refresh_token")
                        Task {
                            await self?.oauthTokenCache.clear()
                            self?.fetchOAuthUsage(retryOnUnauthorized: false, completion: completion)
                        }
                    } else {
                        Task { await self?.oauthTokenCache.clear() }
                        complete(.failure(UsageError.unauthorized))
                    }
                    return
                case 429:
                    complete(.failure(UsageError.fromRateLimitResponse(http)))
                    return
                default:
                    complete(.failure(UsageError.httpError(statusCode: http.statusCode)))
                    return
                }
            }
            if let raw = String(data: data, encoding: .utf8) {
                AppLog.trace(.api, "Claude OAuth usage response body: \(raw.prefix(500))")
            }

            let decoder = JSONDecoder()
            do {
                // 复用现有 UsageResponse 解码器（five_hour/seven_day/opus/sonnet 字段名一致）
                let baseResponse = try decoder.decode(UsageResponse.self, from: data)
                // 与 Cookie 路径一致：限额窗口全为 null 说明该账号未开放用量看板，
                // 不是解码失败，也不是凭据失效。
                if baseResponse.isUsageDashboardUnavailable {
                    AppLog.event(.api, "Claude OAuth usage response carried no limit windows (member_dashboard_available=\(baseResponse.member_dashboard_available.map(String.init) ?? "nil")); treating this account as having no usage dashboard")
                    complete(.failure(UsageError.usageDashboardUnavailable))
                    return
                }
                var usageData = baseResponse.toUsageData()

                // 尝试额外解码 extra_usage 字段
                // Issue #64: 此前四层 try? 静默吞掉失败原因，导致无法判断是
                // 「字段不存在」「字段名不同」还是「结构不匹配」，这里改为显式分支打日志诊断。
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    if let extraJson = json["extra_usage"] as? [String: Any] {
                        // 诊断用：即使解码成功也打一行 keys，因为 ExtraUsageResponse 全字段可选，
                        // 字段名对不上时不会抛错，只会静默产出全 nil 的“已禁用”结果。
                        AppLog.trace(.api, "Claude OAuth usage extra_usage keys: \(Array(extraJson.keys).sorted())")
                        if let extraData = try? JSONSerialization.data(withJSONObject: extraJson) {
                            do {
                                let extraResponse = try decoder.decode(ExtraUsageResponse.self, from: extraData)
                                let extraUsageData = extraResponse.toExtraUsageData()
                                AppLog.trace(.api, "Claude OAuth usage extra_usage decoded: enabled=\(extraUsageData?.enabled ?? false)")
                                usageData = UsageData(
                                    fiveHour: usageData.fiveHour,
                                    sevenDay: usageData.sevenDay,
                                    weeklyModels: usageData.weeklyModels,
                                    extraUsage: extraUsageData
                                )
                            } catch {
                                AppLog.warning(.api, "Claude OAuth usage extra_usage could not be decoded: \(error.localizedDescription); keys=\(Array(extraJson.keys))")
                            }
                        } else {
                            AppLog.warning(.api, "Claude OAuth usage extra_usage could not be re-serialised to JSON; keys=\(Array(extraJson.keys))")
                        }
                    } else {
                        AppLog.trace(.api, "Claude OAuth usage response has no extra_usage field; top-level keys: \(Array(json.keys))")
                    }
                }

                complete(.success(usageData))
            } catch {
                AppLog.error(.api, "Claude OAuth usage response could not be decoded: \(error.localizedDescription)")
                complete(.failure(UsageError.decodingError))
            }
        }.resume()
    }

    // MARK: - Async 包装

    /// `fetchUsage(completion:)` 的 async 包装，供结构化并发调用方使用。
    /// 结果用 Result 表达而非 throws，与 completion 版本的错误语义保持一致。
    func fetchUsageResult() async -> Result<UsageData, Error> {
        await withCheckedContinuation { continuation in
            fetchUsage { continuation.resume(returning: $0) }
        }
    }
}

/// 用量查询相关错误
enum UsageError: LocalizedError {
    case invalidURL
    case noData
    case sessionExpired
    case cloudflareBlocked
    case noCredentials
    case networkError
    case requestCancelled          // 被新一轮请求主动取消，不是真实网络故障（不触发失败退避）
    case decodingError
    case usageDashboardUnavailable // 账号套餐未开放用量看板（Free Tier / 未开启成员看板的 Team）
    case unauthorized              // 401 未授权
    case rateLimited(retryAfter: TimeInterval?)  // 429 请求频率过高；retryAfter 为解析后的有效 Retry-After
    case httpError(statusCode: Int)  // 其他 HTTP 错误

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return L.Error.invalidUrl
        case .noData:
            return L.Error.noData
        case .sessionExpired:
            return L.Error.sessionExpired
        case .cloudflareBlocked:
            return L.Error.cloudflareBlocked
        case .noCredentials:
            return L.Error.noCredentials
        case .networkError, .requestCancelled:
            return L.Error.networkFailed
        case .decodingError:
            return L.Error.decodingFailed
        case .usageDashboardUnavailable:
            return L.Error.usageDashboardUnavailable
        case .unauthorized:
            return L.Error.unauthorized
        case .rateLimited:
            return L.Error.rateLimited
        case .httpError(let statusCode):
            return "HTTP 错误: \(statusCode)"
        }
    }
}

extension UsageError {
    /// 由 429 响应构造限流错误，并解析 `Retry-After` 供 UsageFetchBackoffPolicy 使用
    /// - Note: Anthropic 用量接口持续限流时常返回 `Retry-After: 0` 或干脆不返回，
    ///   此时 retryAfter 为 nil，由指数退避兜底
    static func fromRateLimitResponse(_ response: HTTPURLResponse) -> UsageError {
        let header = response.value(forHTTPHeaderField: "Retry-After")
        let retryAfter = UsageFetchBackoffPolicy.retryAfterInterval(from: header, now: Date())
        AppLog.warning(.api, "HTTP 429 from \(response.url?.host ?? "unknown host"); Retry-After: \(header ?? "absent")")
        return .rateLimited(retryAfter: retryAfter)
    }

    /// 把 URLSession 传输层错误映射为 UsageError
    /// - Note: 发起新请求时会主动取消上一轮未完成的请求，其回调收到的 URLError.cancelled
    ///   不能当作网络故障，否则会误触发失败退避
    static func fromTransportError(_ error: Error) -> UsageError {
        (error as? URLError)?.code == .cancelled ? .requestCancelled : .networkError
    }
}

