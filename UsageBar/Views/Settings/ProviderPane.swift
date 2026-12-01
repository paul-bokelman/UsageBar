//
//  ProviderPane.swift
//  UsageBar
//
//  One pane per provider: who's signed in, and which of its limits show in the menu bar.
//

import SwiftUI

struct ProviderPane: View {
    let provider: ProviderType
    @ObservedObject var data: DataRefreshManager
    @ObservedObject private var settings = UserSettings.shared
    @State private var renaming: Account.ID?
    @State private var draftName = ""
    @State private var removing: Account?

    var body: some View {
        Form {
            Section {
                header
            }

            if !accounts.isEmpty {
                Section {
                    ForEach(limits, id: \.self) { type in
                        limitRow(type)
                    }
                } header: {
                    Text("Menu Bar")
                } footer: {
                    if limits.isEmpty {
                        Text("Limits appear once \(provider.displayName) reports usage.")
                            .foregroundStyle(.secondary)
                    }
                }

                Section(provider == .gemini ? "Account" : "Accounts") {
                    ForEach(accounts) { account in
                        accountRow(account)
                    }
                    if provider != .gemini {
                        Button("Add Account…", systemImage: "plus", action: signIn)
                            .buttonStyle(.borderless)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .animation(.default, value: accounts.map(\.id))
        .alert("Remove \(removing?.displayName ?? "account")?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } })) {
            Button("Remove", role: .destructive) {
                if let account = removing { remove(account) }
            }
        } message: {
            Text(provider == .gemini
                 ? "UsageBar stops reading Gemini usage. Antigravity itself stays signed in."
                 : "You can sign in again at any time.")
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 10) {
            ProviderLogo(provider: provider, size: 64)
                .shadow(color: .black.opacity(0.12), radius: 3, y: 1.5)
            VStack(spacing: 2) {
                Text(provider.displayName)
                    .font(.title2.weight(.semibold))
                if let current = currentAccount {
                    Text(current.displayName)
                        .foregroundStyle(.secondary)
                } else {
                    Text(provider == .gemini ? "Reads your quota from Antigravity" : "Not signed in")
                        .foregroundStyle(.secondary)
                }
            }
            if accounts.isEmpty {
                Button(provider == .gemini ? "Connect Antigravity" : "Sign In…", action: signIn)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    // MARK: - Limits

    private func limitRow(_ type: LimitType) -> some View {
        Toggle(isOn: Binding(get: { settings.isLimitShown(type) }, set: { settings.setLimit(type, shown: $0) })) {
            HStack(spacing: 10) {
                LimitGlyph(type: type, percentage: percentage(type), size: 20)
                Text(type.shortName(in: data.usageData))
                Spacer()
                Text(percentage(type).map { "\(Int($0.rounded()))%" } ?? "–")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .toggleStyle(.switch)
    }

    /// Limits this provider reports right now
    private var limits: [LimitType] {
        UserSettings.availableLimitTypes(
            usageData: provider == .claude ? data.usageData : nil,
            codexUsageData: provider == .codex ? data.codexUsageData : nil,
            geminiUsageData: provider == .gemini ? data.geminiUsageData : nil
        )
    }

    private func percentage(_ type: LimitType) -> Double? {
        switch type {
        case .fiveHour: data.usageData?.fiveHour?.percentage
        case .sevenDay: data.usageData?.sevenDay?.percentage
        case .extraUsage: data.usageData?.extraUsage?.percentage
        case .opusWeekly: data.usageData?.opus?.percentage
        case .sonnetWeekly: data.usageData?.sonnet?.percentage
        case .codexPrimary: data.codexUsageData?.primary?.percentage
        case .codexSecondary: data.codexUsageData?.secondary?.percentage
        case .codexExtraUsage: data.codexUsageData?.extraUsage.map { $0.isExhausted ? 100 : 0 }
        case .geminiFiveHour: data.geminiUsageData?.fiveHour?.percentage
        case .geminiWeekly: data.geminiUsageData?.weekly?.percentage
        case .antigravityThirdPartyFiveHour: data.geminiUsageData?.thirdPartyFiveHour?.percentage
        case .antigravityThirdPartyWeekly: data.geminiUsageData?.thirdPartyWeekly?.percentage
        }
    }

    // MARK: - Accounts

    @ViewBuilder
    private func accountRow(_ account: Account) -> some View {
        let isCurrent = account.id == currentAccount?.id
        HStack(spacing: 10) {
            Monogram(name: account.displayName, tint: isCurrent ? .accentColor : .gray)
            if renaming == account.id {
                TextField("Name", text: $draftName, prompt: Text(account.organizationName))
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { commitRename(account) }
                    .onExitCommand { renaming = nil }
                Button("Cancel") { renaming = nil }
                    .controlSize(.small)
                    .keyboardShortcut(.cancelAction)
                Button("Save") { commitRename(account) }
                    .controlSize(.small)
                    .keyboardShortcut(.defaultAction)
            } else {
                VStack(alignment: .leading, spacing: 1) {
                    Text(account.displayName)
                    if account.alias?.isEmpty == false {
                        Text(account.organizationName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if isCurrent && accounts.count > 1 {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .fontWeight(.semibold)
                }
                accountMenu(account)
            }
        }
        .contentShape(.rect)
        .onTapGesture {
            guard renaming == nil, !isCurrent else { return }
            switchTo(account)
        }
        .contextMenu { accountMenuItems(account) }
    }

    private func accountMenu(_ account: Account) -> some View {
        Menu {
            accountMenuItems(account)
        } label: {
            Image(systemName: "ellipsis.circle")
                .foregroundStyle(.secondary)
        }
        .menuStyle(.button)
        .buttonStyle(.borderless)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("Account options")
    }

    @ViewBuilder
    private func accountMenuItems(_ account: Account) -> some View {
        if account.id != currentAccount?.id {
            Button("Use This Account") { switchTo(account) }
        }
        Button("Rename…") {
            draftName = account.alias ?? ""
            renaming = account.id
        }
        if provider == .gemini {
            Button("Open Antigravity") { GeminiAPIService.shared.openAntigravity() }
        } else if !account.organizationId.isEmpty {
            Button("Copy Organization ID") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(account.organizationId, forType: .string)
            }
        }
        Divider()
        Button(provider == .gemini ? "Disconnect…" : "Remove…", role: .destructive) { removing = account }
    }

    // MARK: - Provider Plumbing

    private var accounts: [Account] {
        switch provider {
        case .claude: settings.accounts
        case .codex: settings.codexAccounts
        case .gemini: settings.geminiAccounts
        }
    }

    private var currentAccount: Account? {
        switch provider {
        case .claude: settings.currentAccount
        case .codex: settings.currentCodexAccount
        case .gemini: settings.currentGeminiAccount
        }
    }

    private func signIn() {
        switch provider {
        case .claude: WebLoginWindowManager.shared.showLoginWindow()
        case .codex: WebLoginWindowManager.shared.showCodexLoginWindow()
        case .gemini: GeminiAPIService.shared.connectInteractively()
        }
    }

    private func switchTo(_ account: Account) {
        switch provider {
        case .claude: settings.switchToAccount(account)
        case .codex: settings.switchToCodexAccount(account)
        case .gemini: break  // one Google account at a time
        }
    }

    private func commitRename(_ account: Account) {
        let alias = draftName.trimmingCharacters(in: .whitespaces)
        let value = alias.isEmpty ? nil : alias
        switch provider {
        case .claude: settings.updateAccount(account, alias: value)
        case .codex: settings.updateCodexAccount(account, alias: value)
        case .gemini: settings.updateGeminiAccount(account, alias: value)
        }
        renaming = nil
    }

    private func remove(_ account: Account) {
        switch provider {
        case .claude: settings.removeAccount(account)
        case .codex: settings.removeCodexAccount(account)
        case .gemini:
            settings.removeGeminiAccount(account)
            GeminiAPIService.shared.disconnect()  // don't reconnect on next launch
        }
        removing = nil
    }
}

/// Contacts-style initials avatar
private struct Monogram: View {
    let name: String
    let tint: Color

    var body: some View {
        let initials = name.split(whereSeparator: { $0 == " " || $0 == "." || $0 == "@" })
            .prefix(2).compactMap(\.first).map { String($0).uppercased() }.joined()
        Text(initials.isEmpty ? "?" : initials)
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: 26, height: 26)
            .background(tint.gradient, in: .circle)
    }
}
