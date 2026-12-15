//
//  AccountStore.swift
//  UsageBar
//
//  Extracted from UserSettings.swift (审计报告 4.1)：账户 CRUD、Keychain 持久化、
//  当前账户 ID、silentlyUpdate*Token 等多账户逻辑独立成一个可组合的 ObservableObject。
//  UserSettings 通过 accountStore 属性持有并转发，对外 API 保持不变。
//

import Foundation
import Combine

/// 多账户（Claude + Codex）存储、持久化与切换逻辑
final class AccountStore: ObservableObject {

    private let defaults = UserDefaults.standard
    private let keychain = KeychainManager.shared
    /// Keychain writes run off the main thread but strictly in order: each save stores the whole
    /// list, so an older snapshot finishing last would bring back an already-rotated (dead) token.
    private let saveQueue = DispatchQueue(label: "com.paulbokelman.UsageBar.accountStore.save", qos: .userInitiated)

    // MARK: - Claude 账户

    /// 账户列表（存储在 Keychain 中）
    @Published var accounts: [Account] {
        didSet {
            saveAccounts()
        }
    }

    /// 当前激活账户的 ID（存储在 UserDefaults 中）
    @Published var currentAccountId: UUID? {
        didSet {
            #if DEBUG
            let key = "DEBUG_currentAccountId"
            #else
            let key = "currentAccountId"
            #endif
            if let id = currentAccountId {
                defaults.set(id.uuidString, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }
    }

    /// 当前激活的账户
    var currentAccount: Account? {
        guard let id = currentAccountId else { return accounts.first }
        return accounts.first { $0.id == id } ?? accounts.first
    }

    /// Claude Session Key（计算属性，指向当前账户）
    var sessionKey: String {
        get { currentAccount?.sessionKey ?? "" }
        set {
            guard let id = currentAccountId,
                  let index = accounts.firstIndex(where: { $0.id == id }) else { return }
            accounts[index].sessionKey = newValue
        }
    }

    /// 当前账户的显示名称
    var currentAccountName: String? { currentAccount?.displayName }

    // MARK: - Codex 账户

    /// Codex 账户列表（存储在独立 Keychain key "accounts_codex" 中，不干扰 Claude 数据）
    @Published var codexAccounts: [Account] {
        didSet {
            saveCodexAccounts()
        }
    }

    /// 当前激活的 Codex 账户 ID（存储在 UserDefaults 中）
    @Published var currentCodexAccountId: UUID? {
        didSet {
            #if DEBUG
            let key = "DEBUG_currentCodexAccountId"
            #else
            let key = "currentCodexAccountId"
            #endif
            if let id = currentCodexAccountId {
                defaults.set(id.uuidString, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }
    }

    /// 当前激活的 Codex 账户
    var currentCodexAccount: Account? {
        guard let id = currentCodexAccountId else { return codexAccounts.first }
        return codexAccounts.first { $0.id == id } ?? codexAccounts.first
    }

    /// Codex Session Token（计算属性，指向当前 Codex 账户的 sessionKey 字段）
    var codexSessionToken: String {
        currentCodexAccount?.sessionKey ?? ""
    }

    /// Codex 认证信息是否已配置
    var hasValidCodexCredentials: Bool {
        !codexSessionToken.isEmpty
    }

    // MARK: - Gemini account

    /// Gemini accounts (Keychain key "accounts_gemini").
    ///
    /// Gemini usage comes from Antigravity's single Google sign-in, so the list holds at most
    /// one entry; a new sign-in replaces it.
    @Published var geminiAccounts: [Account] {
        didSet {
            saveGeminiAccounts()
        }
    }

    var currentGeminiAccount: Account? { geminiAccounts.first }

    var currentGeminiAccountId: UUID? { currentGeminiAccount?.id }

    var hasValidGeminiCredentials: Bool { currentGeminiAccount != nil }

    // MARK: - Initialization

    init() {
        // Claude is OAuth-only: drop any leftover session-cookie accounts
        let storedAccounts = keychain.loadAccounts() ?? []
        let loadedAccounts = storedAccounts.filter { ClaudeAPIService.isOAuthRefreshToken($0.sessionKey) }

        #if DEBUG
        let currentAccountIdKey = "DEBUG_currentAccountId"
        let codexCurrentAccountIdKey = "DEBUG_currentCodexAccountId"
        #else
        let currentAccountIdKey = "currentAccountId"
        let codexCurrentAccountIdKey = "currentCodexAccountId"
        #endif

        self.accounts = loadedAccounts
        self.currentAccountId = defaults.string(forKey: currentAccountIdKey)
            .flatMap(UUID.init(uuidString:))
            .flatMap { id in loadedAccounts.contains { $0.id == id } ? id : nil }
            ?? loadedAccounts.first?.id

        let loadedCodexAccounts = keychain.loadCodexAccounts() ?? []
        self.codexAccounts = loadedCodexAccounts
        self.currentCodexAccountId = defaults.string(forKey: codexCurrentAccountIdKey)
            .flatMap(UUID.init(uuidString:))
            ?? loadedCodexAccounts.first?.id

        self.geminiAccounts = Array((keychain.loadGeminiAccounts() ?? []).prefix(1))

        if loadedAccounts.count != storedAccounts.count {
            AppLog.event(.settings, "Removed \(storedAccounts.count - loadedAccounts.count) legacy session-cookie Claude account(s)")
            saveAccounts()
        }
    }

    // MARK: - Claude Account Management

    /// 保存账户列表到 Keychain
    private func saveAccounts() {
        let snapshot = accounts
        saveQueue.async { [keychain] in
            _ = keychain.saveAccounts(snapshot)
        }
    }

    /// Adds a Claude account, or renews the stored one when the same organization signs in again
    /// (keeping its id and alias).
    /// - Returns: the stored account
    @discardableResult
    func addAccount(_ account: Account) -> Account {
        if !account.organizationId.isEmpty,
           let index = accounts.firstIndex(where: { $0.organizationId == account.organizationId }) {
            accounts[index].sessionKey = account.sessionKey
            accounts[index].organizationName = account.organizationName
            let stored = accounts[index]
            AppLog.event(.settings, "Renewed Claude account: \(stored.displayName)")
            if stored.id == currentAccount?.id {
                postAccountChanged(provider: .claude)
            }
            return stored
        }

        let isFirstAccount = accounts.isEmpty
        accounts.append(account)
        AppLog.event(.settings, "Added Claude account: \(account.displayName)")
        if isFirstAccount {
            currentAccountId = account.id
            postAccountChanged(provider: .claude)
        }
        return account
    }

    /// 删除账户
    /// - Parameter account: 要删除的账户
    func removeAccount(_ account: Account) {
        guard let index = accounts.firstIndex(where: { $0.id == account.id }) else { return }

        let wasCurrentAccount = (currentAccountId == account.id)
        accounts.remove(at: index)

        // 如果删除的是当前账户，切换到第一个账户
        if wasCurrentAccount {
            currentAccountId = accounts.first?.id
            // 发送账户变更通知
            postAccountChanged(provider: .claude)
        }

        AppLog.event(.settings, "Removed Claude account: \(account.displayName)")
    }

    /// 切换到指定账户
    /// - Parameter account: 要切换到的账户
    func switchToAccount(_ account: Account) {
        guard account.id != currentAccountId else { return }
        guard accounts.contains(where: { $0.id == account.id }) else { return }

        currentAccountId = account.id
        AppLog.event(.settings, "Switched to Claude account: \(account.displayName)")

        // 发送账户变更通知
        postAccountChanged(provider: .claude)
    }

    /// 更新账户信息
    /// - Parameters:
    ///   - account: 要更新的账户
    ///   - alias: 新的别名（可选）
    func updateAccount(_ account: Account, alias: String?) {
        guard let index = accounts.firstIndex(where: { $0.id == account.id }) else { return }
        accounts[index].alias = alias
        let displayName = accounts[index].displayName
        AppLog.event(.settings, "Renamed Claude account to: \(displayName)")
    }

    /// 静默更新 Claude 账户的 session-token（不触发 accountChanged 通知）
    /// 用于 OAuth refresh_token 轮换场景——只更新持久化数据，不触发重新拉取循环
    ///
    /// - Important: 用 `oldToken` 反查账号，而不是写「当前选中账号」。刷新是异步的，
    ///   回调到达时用户可能已经切走，按「当前」写会把 A 的新 token 写进 B 的条目；
    ///   而 refresh_token 一经轮换旧值即失效，那会让两个账号同时永久登出。
    func silentlyUpdateClaudeSessionToken(_ newToken: String, replacing oldToken: String) {
        switch AccountTokenRotation.resolve(accounts: accounts, replacing: oldToken, with: newToken) {
        case .apply(let index):
            // Account 是 struct，下标赋值触发 accounts.didSet → saveAccounts()，自动持久化
            accounts[index].sessionKey = newToken
            AppLog.event(.auth, "Claude session-token silently updated after an automatic renewal")
        case .skip(.accountGone):
            AppLog.warning(.auth, "Dropped a rotated Claude session-token: the account that started the refresh is gone from the store (deleted, or already overwritten by another refresh)")
        case .skip(.unchanged), .skip(.emptyToken):
            break
        }
    }

    // MARK: - Codex Account Management

    private func saveCodexAccounts() {
        let snapshot = codexAccounts
        saveQueue.async { [keychain] in
            _ = keychain.saveCodexAccounts(snapshot)
        }
    }

    /// 添加/更新 Codex 账户
    /// - Returns: (存储后的账户, 是否是新增的第一个 Codex 账户)
    ///   第二个返回值供调用方判断是否需要执行"首次接入 Codex"的一次性初始化逻辑
    @discardableResult
    func addCodexAccount(_ account: Account) -> (account: Account, wasFirstCodexAccount: Bool) {
        let stableId = account.organizationId.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let existingIndex = codexAccounts.firstIndex { existing in
            if !stableId.isEmpty {
                let existingStableId = existing.organizationId.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                return existingStableId == stableId || existing.sessionKey == account.sessionKey
            }
            return existing.sessionKey == account.sessionKey
        }

        if let index = existingIndex {
            if codexAccounts[index].sessionKey != account.sessionKey {
                CodexAccessTokenStore.shared.delete(credential: codexAccounts[index].sessionKey)
            }
            codexAccounts[index].sessionKey = account.sessionKey
            codexAccounts[index].organizationId = account.organizationId
            codexAccounts[index].organizationName = account.organizationName
            codexAccounts[index].provider = .codex
            if currentCodexAccountId == nil {
                currentCodexAccountId = codexAccounts[index].id
            }
            AppLog.event(.settings, "Updated existing Codex account: \(self.codexAccounts[index].displayName)")
            postAccountChanged(provider: .codex)
            return (codexAccounts[index], false)
        }

        let wasFirstCodexAccount = codexAccounts.isEmpty
        var storedAccount = account
        storedAccount.provider = .codex
        codexAccounts.append(storedAccount)
        if codexAccounts.count == 1 {
            currentCodexAccountId = storedAccount.id
        }
        AppLog.event(.settings, "Added Codex account: \(storedAccount.displayName)")
        postAccountChanged(provider: .codex)
        return (storedAccount, wasFirstCodexAccount)
    }

    func removeCodexAccount(_ account: Account) {
        CodexAccessTokenStore.shared.delete(credential: account.sessionKey)
        guard let index = codexAccounts.firstIndex(where: { $0.id == account.id }) else { return }
        let wasCurrent = (currentCodexAccountId == account.id)
        codexAccounts.remove(at: index)
        if wasCurrent {
            currentCodexAccountId = codexAccounts.first?.id
            postAccountChanged(provider: .codex)
        }
        AppLog.event(.settings, "Removed Codex account: \(account.displayName)")
    }

    func switchToCodexAccount(_ account: Account) {
        guard account.id != currentCodexAccountId else { return }
        guard codexAccounts.contains(where: { $0.id == account.id }) else { return }
        currentCodexAccountId = account.id
        AppLog.event(.settings, "Switched to Codex account: \(account.displayName)")
        postAccountChanged(provider: .codex)
    }

    func updateCodexAccount(_ account: Account, alias: String?) {
        guard let index = codexAccounts.firstIndex(where: { $0.id == account.id }) else { return }
        codexAccounts[index].alias = alias
        AppLog.event(.settings, "Renamed Codex account to: \(self.codexAccounts[index].displayName)")
    }

    /// 静默更新 Codex 账户的 session-token（不触发 accountChanged 通知）
    /// 用于自动续期场景——只更新持久化数据，不触发重新拉取循环
    ///
    /// - Important: 同 `silentlyUpdateClaudeSessionToken`，用 `oldToken` 反查账号而非写
    ///   「当前选中账号」。Codex 静默刷新最长可跑 25 秒，切换账号的窗口比 Claude 侧更大。
    func silentlyUpdateCodexSessionToken(_ newToken: String, replacing oldToken: String) {
        switch AccountTokenRotation.resolve(accounts: codexAccounts, replacing: oldToken, with: newToken) {
        case .apply(let index):
            // Account 是 struct，下标赋值触发 codexAccounts.didSet → saveCodexAccounts()，自动持久化
            codexAccounts[index].sessionKey = newToken
            AppLog.event(.auth, "Codex session-token silently updated after an automatic renewal")
        case .skip(.accountGone):
            AppLog.warning(.auth, "Dropped a rotated Codex session-token: the account that started the refresh is gone from the store (deleted, or already overwritten by another refresh)")
        case .skip(.unchanged), .skip(.emptyToken):
            break
        }
    }

    // MARK: - Gemini Account Management

    private func saveGeminiAccounts() {
        let snapshot = geminiAccounts
        saveQueue.async { [keychain] in
            _ = keychain.saveGeminiAccounts(snapshot)
        }
    }

    /// Stores the signed-in Google account, replacing any previous one.
    /// - Returns: the stored account, and whether Gemini was not configured before.
    @discardableResult
    func setGeminiAccount(_ account: Account) -> (account: Account, wasFirstGeminiAccount: Bool) {
        let wasFirst = geminiAccounts.isEmpty
        var stored = account
        stored.provider = .gemini
        if let existing = geminiAccounts.first {
            let sameAccount = existing.organizationId.lowercased() == account.organizationId.lowercased()
            if sameAccount {
                // Keep the id (notification state, alias) when the same Google account signs in again
                stored = existing
                stored.organizationName = account.organizationName
                stored.sessionKey = account.sessionKey
            } else {
            }
        }
        geminiAccounts = [stored]
        AppLog.event(.settings, "Set Gemini account: \(stored.displayName)")
        postAccountChanged(provider: .gemini)
        return (stored, wasFirst)
    }

    func removeGeminiAccount(_ account: Account) {
        guard geminiAccounts.contains(where: { $0.id == account.id }) else { return }
        geminiAccounts.removeAll { $0.id == account.id }
        AppLog.event(.settings, "Removed Gemini account: \(account.displayName)")
        postAccountChanged(provider: .gemini)
    }

    func updateGeminiAccount(_ account: Account, alias: String?) {
        guard let index = geminiAccounts.firstIndex(where: { $0.id == account.id }) else { return }
        geminiAccounts[index].alias = alias
        AppLog.event(.settings, "Renamed Gemini account to: \(self.geminiAccounts[index].displayName)")
    }

    // MARK: - Shared Helpers

    private func postAccountChanged(provider: ProviderType) {
        NotificationCenter.default.post(
            name: .accountChanged,
            object: nil,
            userInfo: [Notification.UserInfoKey.provider: provider.rawValue]
        )
    }
}
