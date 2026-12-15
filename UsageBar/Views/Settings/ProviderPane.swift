//
//  ProviderPane.swift
//  UsageBar
//
//  One pane per provider: who's signed in, how its menu bar icons and popover column look, and its colors.
//

import SwiftUI

struct ProviderPane: View {
    let provider: ProviderType
    @ObservedObject var data: DataRefreshManager
    weak var button: NSStatusBarButton?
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
                Section("Menu Bar") {
                    appearanceRows
                }

                Section("Popover") {
                    popoverRows
                }

                Section {
                    Picker("Colors", selection: pref(\.palette)) {
                        Text("Brand").tag(LimitPalette.brand)
                        Text("Classic").tag(LimitPalette.classic)
                        Text("Custom").tag(LimitPalette.custom)
                    }
                    .pickerStyle(.segmented)
                    ForEach(limits, id: \.self) { type in
                        limitRow(type)
                    }
                } header: {
                    Text("Limits")
                } footer: {
                    limitsFooter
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
        .animation(.default, value: canMergeRings)
        .animation(.default, value: prefs)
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

    /// Big and centered with the sign-in button until connected; then a compact row, leaving room for the options
    @ViewBuilder
    private var header: some View {
        if accounts.isEmpty {
            VStack(spacing: 10) {
                ProviderLogo(provider: provider, size: 64)
                    .shadow(color: .black.opacity(0.12), radius: 3, y: 1.5)
                VStack(spacing: 2) {
                    Text(provider.displayName)
                        .font(.title2.weight(.semibold))
                    Text(provider == .gemini ? "Reads your quota from Antigravity" : "Not signed in")
                        .foregroundStyle(.secondary)
                }
                Button(provider == .gemini ? "Connect Antigravity" : "Sign In…", action: signIn)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .padding(.top, 4)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        } else {
            HStack(spacing: 12) {
                ProviderLogo(provider: provider, size: 36)
                    .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
                VStack(alignment: .leading, spacing: 1) {
                    Text(provider.displayName)
                        .font(.headline)
                    if let current = currentAccount {
                        Text(current.displayName)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
        }
    }

    // MARK: - Appearance

    @ViewBuilder
    private var appearanceRows: some View {
        LabeledContent("Style") {
            ThumbnailPicker(selection: pref(\.style), options: IconStyleMode.allCases, title: \.shortName) { style in
                MenuBarIconThumbnail(data: data, provider: provider, overrides: .init(style: style), button: button)
            }
        }
        LabeledContent("Show") {
            ThumbnailPicker(selection: pref(\.content), options: [.percentageOnly, .both, .iconOnly], title: \.shortName) { content in
                MenuBarIconThumbnail(data: data, provider: provider, overrides: .init(content: content), button: button)
            }
        }
        if canMergeRings {
            LabeledContent("Layout") {
                ThumbnailPicker(selection: pref(\.ringLayout), options: RingLayout.allCases, title: \.shortName) { layout in
                    MenuBarIconThumbnail(data: data, provider: provider, overrides: .init(content: .percentageOnly, ringLayout: layout), button: button)
                }
            }
        }
        // Only while some icon would draw a number: not for Logo, nor when every ring is merged
        if prefs.content != .iconOnly && hasNumberedIcon {
            Toggle("Show percentage", isOn: pref(\.showsPercentage))
                .toggleStyle(.switch)
        }
    }

    private var prefs: ProviderPreferences { settings.preferences(for: provider) }

    /// A binding to one field of this provider's preferences
    private func pref<Value>(_ keyPath: WritableKeyPath<ProviderPreferences, Value>) -> Binding<Value> {
        Binding(
            get: { settings.preferences(for: provider)[keyPath: keyPath] },
            set: { value in
                var updated = settings.preferences(for: provider)
                updated[keyPath: keyPath] = value
                settings.setPreferences(updated, for: provider)
            }
        )
    }

    /// Limits showing in the menu bar that have a reading
    private var shownLimits: [LimitType] {
        limits.filter { settings.isLimitShown($0) && percentage($0) != nil }
    }

    /// The merged layouts only change anything while a 5-hour/weekly pair both show
    private var canMergeRings: Bool {
        RingPairing.canMerge(shownLimits, pairs: UserSettings.ringPairs)
    }

    /// Whether any icon would still draw a number: merged pairs never do
    private var hasNumberedIcon: Bool {
        guard prefs.ringLayout.isMerged else { return true }
        return RingPairing.slots(shownLimits, pairs: UserSettings.ringPairs).contains {
            if case .single = $0 { return true } else { return false }
        }
    }

    // MARK: - Popover

    @ViewBuilder
    private var popoverRows: some View {
        LabeledContent("Graph") {
            ThumbnailPicker(selection: pref(\.graph), options: GraphDisplayType.allCases, title: \.shortName) { type in
                GraphThumbnail(type: type, primary: graphColors.primary, secondary: graphColors.secondary)
            }
        }
        if prefs.graph == .pace {
            Toggle(isOn: pref(\.paceWeekdaysOnly)) {
                Text("Weekdays only")
                Text("Weekends don't count toward weekly pace")
            }
        }
        Toggle(isOn: pref(\.showsRemaining)) {
            Text("Show remaining")
            Text("Fill with what's left, not what's used. Also flips the menu bar icons")
        }
        Toggle(isOn: pref(\.popoverShowsAllLimits)) {
            Text("Include hidden limits")
            Text("List limits even when they're off in the menu bar")
        }
    }

    /// This provider's 5-hour and weekly colors, for the graph thumbnails
    private var graphColors: (primary: Color, secondary: Color) {
        let pair = UserSettings.ringPairs.first { $0.outer.provider == provider }!
        return (Color(nsColor: UsageColorScheme.currentBaseColor(pair.outer)), Color(nsColor: UsageColorScheme.currentBaseColor(pair.inner)))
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
                if prefs.palette == .custom {
                    LimitColorSwatch(type: type, title: type.shortName(in: data.usageData), hex: customColor(type))
                        .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .toggleStyle(.switch)
    }

    @ViewBuilder
    private var limitsFooter: some View {
        if limits.isEmpty {
            Text("Limits appear once \(provider.displayName) reports usage.")
                .foregroundStyle(.secondary)
        } else if prefs.palette == .custom {
            HStack(alignment: .firstTextBaseline) {
                Text("Click a color to change it. Custom colors start from \(provider.displayName)'s brand colors, and each deepens as its limit runs low.")
                    .foregroundStyle(.secondary)
                Spacer()
                if !prefs.customColors.isEmpty {
                    Button("Reset All") {
                        settings.updatePreferences(for: provider) { $0.customColors = [:] }
                    }
                    .controlSize(.small)
                }
            }
        } else if prefs.style == .monochrome {
            Text("Mono menu bar icons ignore colors; the popover still uses them.")
                .foregroundStyle(.secondary)
        }
    }

    /// This limit's custom base color, nil while it uses its brand color
    private func customColor(_ type: LimitType) -> Binding<String?> {
        Binding(
            get: { prefs.customColors[type.rawValue] },
            set: { hex in
                settings.updatePreferences(for: provider) { $0.customColors[type.rawValue] = hex }
            }
        )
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
        // Only the current account is fetched, so only it can be known to have expired
        let needsSignIn = isCurrent && data.needsSignIn.contains(provider)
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
                    if needsSignIn {
                        Text("Session expired")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    } else if account.alias?.isEmpty == false {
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
                if needsSignIn {
                    Button(signInAgainTitle, systemImage: "arrow.clockwise", action: signInAgain)
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .foregroundStyle(.orange)
                        .help(signInAgainTitle)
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
            Button(signInAgainTitle, action: signInAgain)
        } else {
            Button(signInAgainTitle, action: signInAgain)
            if !account.organizationId.isEmpty {
                Button("Copy Organization ID") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(account.organizationId, forType: .string)
                }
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

    private var signInAgainTitle: String {
        provider == .gemini ? "Open Antigravity" : "Sign In Again…"
    }

    /// Renews an existing account: same browser sign-in as adding one, which updates the matching account in place.
    /// Gemini's sign-in belongs to Antigravity, so that opens instead.
    private func signInAgain() {
        if provider == .gemini {
            GeminiAPIService.shared.openAntigravity()
        } else {
            signIn()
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
