//
//  MenuBarManager.swift
//  UsageBar
//

import SwiftUI
import AppKit
import Combine

/// 刷新状态管理器
/// 用于在视图间同步刷新状态，支持响应式更新
class RefreshState: ObservableObject {
    /// 是否正在刷新
    @Published var isRefreshing = false
    /// 当前正在刷新的 Provider；nil 表示全量刷新
    @Published var refreshingProvider: ProviderType?
    /// 是否可以刷新（防抖控制）
    @Published var canRefresh = true
    /// 各 Provider 最近一次成功获取数据的时间，出错时告诉用户界面上的数据来自什么时候
    @Published var lastSuccessAt: [ProviderType: Date] = [:]

    func isRefreshingProvider(_ provider: ProviderType) -> Bool {
        isRefreshing && (refreshingProvider == nil || refreshingProvider == provider)
    }
}

/// 菜单栏管理器
/// 负责协调 UI 和数据层，管理设置窗口
final class MenuBarManager {
    // MARK: - Properties

    /// UI 管理器
    private let ui = MenuBarUI()
    /// 数据刷新管理器
    private let dataManager = DataRefreshManager()
    /// 设置窗口
    private var settingsWindow: NSWindow?
    private var settingsTabs: SettingsTabsController?
    private let settings = UserSettings.shared
    /// Combine 订阅集合
    private var cancellables = Set<AnyCancellable>()
    /// Observers for the settings window (close / became key); removed when it closes
    private var settingsWindowObservers: [NSObjectProtocol] = []

    /// 刷新状态管理器（从 dataManager 引用）
    var refreshState: RefreshState {
        return dataManager.refreshState
    }

    // MARK: - Initialization

    init() {
        ui.configureClickHandler(target: self, action: #selector(handleClick))
        setupDataBindings()
        setupSettingsObservers()
    }

    /// Redraw the menu bar icon when any provider's data changes. @Published fires in willSet, so
    /// the three are coalesced onto the next main-queue turn and read back from dataManager then:
    /// one redraw per refresh instead of three, always with the new values.
    private func setupDataBindings() {
        Publishers.Merge3(
            dataManager.$usageData.map { _ in () },
            dataManager.$codexUsageData.map { _ in () },
            dataManager.$geminiUsageData.map { _ in () }
        )
        .debounce(for: .milliseconds(10), scheduler: DispatchQueue.main)
        .sink { [weak self] in self?.updateMenuBarIcon() }
        .store(in: &cancellables)
    }

    /// Either button toggles the popover
    @objc private func handleClick(_ sender: NSStatusBarButton) {
        togglePopover()
    }

    private func handleMenuAction(_ action: UsageDetailView.MenuAction) {
        switch action {
        case .refresh:
            dataManager.handleManualRefresh()
        case .refreshClaude:
            dataManager.handleClaudeOnlyRefresh()
        case .refreshCodex:
            dataManager.handleCodexOnlyRefresh()
        case .refreshGemini:
            dataManager.handleGeminiOnlyRefresh()
        case .geminiRelogin:
            closePopover()
            GeminiAPIService.shared.openAntigravity()
        case .settings:
            closePopover()
            openSettingsWindow()
        case .about:
            closePopover()
            openSettingsWindow(pane: .about)
        case .account(let provider):
            closePopover()
            openSettingsWindow(pane: SettingsPane(provider: provider))
        case .claudeRelogin:
            closePopover()
            WebLoginWindowManager.shared.showLoginWindow()
        case .codexRelogin:
            closePopover()
            WebLoginWindowManager.shared.showCodexLoginWindow()
        }
    }

    /// 设置设置变更观察者
    /// 监听设置变更、刷新频率变更等通知
    private func setupSettingsObservers() {
        // NotificationCenter 的 post 发生在哪个线程，publisher 就在哪个线程收，不能假定是主线程
        // （TimerManager 等下游依赖主 RunLoop），统一 receive(on:) 到主线程再处理。
        let settingsChanged = NotificationCenter.default.publisher(for: .settingsChanged)
            .receive(on: DispatchQueue.main)

        // 图标缓存清理 + 重绘需要即时反馈，不做防抖
        settingsChanged
            .sink { [weak self] _ in
                guard let self = self else { return }
                // 设置改变时清除图标缓存（显示模式可能改变）
                self.ui.clearIconCache()

                // 立即更新图标，无需等待
                self.updateMenuBarIcon()
            }
            .store(in: &cancellables)

        // 菜单栏实际明暗变化（换壁纸等）：彩色图标的数字与背景色都依赖它，
        // 缓存键不含外观，必须先清缓存再重绘
        NotificationCenter.default.publisher(for: .menuBarAppearanceChanged)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self = self else { return }
                self.ui.clearIconCache()
                self.updateMenuBarIcon()
            }
            .store(in: &cancellables)

        // 口径切换：不直接重画，交给动画逐帧过渡到新口径。
        // 缓存不清 —— 键里已含口径，两个口径的图各自留着，切回去时直接命中
        NotificationCenter.default.publisher(for: .remainingModeToggled)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] note in
                guard let self = self, let provider = note.userInfo?["provider"] as? ProviderType else { return }
                // Posted only on a real change (see UserSettings.providerPreferences), so the
                // opposite of the new value is where it came from
                let to = self.settings.preferences(for: provider).showsRemaining
                self.ui.animateRemainingModeTransition(
                    provider: provider,
                    from: !to,
                    to: to,
                    usageData: self.dataManager.usageData,
                    codexUsageData: self.dataManager.codexUsageData,
                    geminiUsageData: self.dataManager.geminiUsageData
                )
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .refreshIntervalChanged)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                // 只重排定时器，不立即请求（原因见 handleRefreshIntervalChanged）
                self?.dataManager.handleRefreshIntervalChanged()
            }
            .store(in: &cancellables)
        
        // 监听账户变更通知
        NotificationCenter.default.publisher(for: .accountChanged)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notification in
                guard let self = self else { return }
                AppLog.event(.menuBar, "Active account changed; refreshing data")
                let providerRaw = notification.userInfo?[Notification.UserInfoKey.provider] as? String
                let provider = providerRaw.flatMap { ProviderType(rawValue: $0) }
                // 清除图标缓存，确保新数据到达时重新渲染
                self.ui.clearIconCache()
                // 只刷新切换的 Provider，避免另一家的数据和通知状态被误清理
                self.dataManager.handleAccountChanged(provider: provider)
                // 更新菜单栏图标
                self.updateMenuBarIcon()
            }
            .store(in: &cancellables)
    }

    // MARK: - Popover Management

    /// 切换弹出窗口显示状态
    @objc func togglePopover() {
        guard let button = ui.statusItem.button else { return }

        if ui.popover.isShown {
            closePopover()
        } else {
            openPopover(relativeTo: button)
        }
    }

    /// 打开弹出窗口
    private func openPopover(relativeTo button: NSStatusBarButton) {
        // 智能刷新数据
        dataManager.refreshOnPopoverOpen()

        // 创建并设置内容视图
        ui.setPopoverContent(UsageDetailView(
            data: dataManager,
            refreshState: self.refreshState,
            onMenuAction: { [weak self] action in
                self?.handleMenuAction(action)
            }
        ))

        ui.openPopover(relativeTo: button)
    }

    private func closePopover() {
        ui.closePopover()
    }
    
    // MARK: - Data Fetching

    /// 开始数据刷新
    func startRefreshing() {
        dataManager.startRefreshing()
    }
    
    #if DEBUG
    /// Sample data for screenshots; see DemoMode
    func showDemoData() {
        dataManager.usageData = DemoMode.claude
        dataManager.codexUsageData = DemoMode.codex
        dataManager.geminiUsageData = DemoMode.gemini
        if DemoMode.opensPopover {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                self?.togglePopover()
            }
        }
    }
    #endif

    // MARK: - Settings Window
    
    /// Opens Settings on `pane`, or on the pane viewed last when nil.
    /// An accessory app has no Dock icon or app menu, so it turns regular while the window is open.
    func openSettingsWindow(pane: SettingsPane? = nil) {
        if settingsWindow == nil {
            NSApp.setActivationPolicy(.regular)

            let tabs = SettingsTabsController(data: dataManager, button: ui.statusItem.button)
            let window = NSWindow(contentViewController: tabs)
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.toolbarStyle = .preference
            window.collectionBehavior.insert(.moveToActiveSpace)
            window.isReleasedWhenClosed = false
            settingsTabs = tabs
            settingsWindow = window

            let closeObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.willCloseNotification,
                object: window,
                queue: .main
            ) { [weak self] _ in
                guard let self else { return }
                NSApp.setActivationPolicy(.accessory)
                self.settingsWindow = nil
                self.settingsTabs = nil
                self.settingsWindowObservers.forEach(NotificationCenter.default.removeObserver)
                self.settingsWindowObservers.removeAll()
                if self.settings.hasAnyValidCredentials
                    && self.dataManager.usageData == nil
                    && self.dataManager.codexUsageData == nil
                    && self.dataManager.geminiUsageData == nil {
                    self.startRefreshing()
                }
            }

            // Close the popover when Settings becomes key
            let keyObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.didBecomeKeyNotification,
                object: window,
                queue: .main
            ) { [weak self] _ in
                if self?.ui.popover.isShown == true {
                    self?.closePopover()
                }
            }
            settingsWindowObservers = [closeObserver, keyObserver]
        }

        let stored = UserDefaults.standard.string(forKey: SettingsPane.storageKey).flatMap(SettingsPane.init(rawValue:))
        settingsTabs?.select(pane ?? stored ?? .general)
        if let window = settingsWindow, !window.isVisible {
            window.center()
        }
        NSApp.activate()
        settingsWindow?.makeKeyAndOrderFront(nil)

        if ui.popover.isShown {
            closePopover()
        }
    }

    // MARK: - Icon Management

    /// 更新菜单栏图标
    private func updateMenuBarIcon() {
        ui.updateMenuBarIcon(usageData: dataManager.usageData, codexUsageData: dataManager.codexUsageData, geminiUsageData: dataManager.geminiUsageData)
    }
    
    // MARK: - Cleanup
    
    /// 清理所有资源
    /// 在应用退出时调用，停止所有定时器并移除所有观察者
    func cleanup() {
        settingsWindowObservers.forEach(NotificationCenter.default.removeObserver)
        settingsWindowObservers.removeAll()

        // 取消所有 Combine 订阅
        cancellables.removeAll()

        // 清理 UI
        ui.cleanup()

        // 清理数据管理器
        dataManager.cleanup()

        // 关闭窗口
        settingsWindow?.close()
        settingsWindow = nil
    }
    
    deinit {
        cleanup()
    }
}
