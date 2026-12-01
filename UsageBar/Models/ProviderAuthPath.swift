//
//  ProviderAuthPath.swift
//  UsageBar
//
//  Created by f-is-h on 2026-09.
//  Copyright © 2025 f-is-h. All rights reserved.
//

import Foundation

/// 账号凭据决定的认证路径
///
/// 一个账号的凭据形态决定了它该走哪条链路：cookie 账号用 sessionKey /
/// session-token 发 Cookie，OAuth 账号用 refresh_token 换 access_token。
/// The services ask this one place, so every code path splits credentials the same way.
nonisolated enum ProviderAuthPath: String, Equatable, Sendable {

    /// 浏览器 Cookie 凭据：Claude 的 sessionKey、Codex 的 next-auth session-token
    case cookie

    /// OAuth refresh_token 凭据
    case oauth

    // MARK: - 判定

    /// Claude OAuth refresh_token 的前缀
    private static let claudeOAuthPrefix = "sk-ant-ort01-"

    /// Codex（OpenAI）OAuth refresh_token 的前缀。
    /// 旧的 session-token 是 next-auth 加密串，不会命中此前缀。
    private static let codexOAuthPrefix = "rt."

    /// Claude 账号凭据对应的认证路径
    static func forClaude(credential: String) -> ProviderAuthPath {
        credential.hasPrefix(claudeOAuthPrefix) ? .oauth : .cookie
    }

    /// Codex 账号凭据对应的认证路径
    static func forCodex(credential: String) -> ProviderAuthPath {
        credential.hasPrefix(codexOAuthPrefix) ? .oauth : .cookie
    }

}
