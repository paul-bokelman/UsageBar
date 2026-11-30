//
//  MenuBarManager.swift
//  UsageBar
//
//  Created by f-is-h on 2025-10-15.
//  Copyright © 2025 f-is-h. All rights reserved.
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

    /// 处理菜单栏图标点击事件
    /// 左键切换弹出窗口，右键显示菜单
    @objc private func handleClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            // 如果无法获取当前事件，默认作为左键点击处理
            togglePopover()
            return
        }

        if event.type == .rightMouseUp {
            showMenu()
        } else {
            togglePopover()
        }
    }

    /// 显示右键菜单
    private func showMenu() {
        let menu = ui.createStandardMenu(target: self)
        ui.statusItem.menu = menu
        ui.statusItem.button?.performClick(nil)
        ui.statusItem.menu = nil
    }
    
    
    // MARK: - Menu Actions
    
    @objc func openClaudeStatus() {
        if let url = URL(string: "https://status.claude.com") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc func openCodexStatus() {
        if let url = URL(string: "https://status.openai.com/") {
            NSWorkspace.shared.open(url)
        }
    }


    @objc func quitApp() {
        NSApplication.shared.terminate(nil)
    }
    
    /// 处理菜单操作
    /// 关闭弹出窗口并执行相应的操作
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
            openSettingsWindow(tab: .display)
        case .accounts:
            closePopover()
            openSettingsWindow(tab: .accounts)
        case .claudeStatus:
            closePopover()
            openClaudeStatus()
        case .codexStatus:
            closePopover()
            openCodexStatus()
        case .codexRelogin:
            closePopover()
            WebLoginWindowManager.shared.showCodexLoginWindow()
        case .quit:
            quitApp()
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
            .sink { [weak self] _ in
                guard let self = self else { return }
                // 只有真正变化时才会收到这条通知（见 UserSettings.showRemainingMode），
                // 所以取反就是切换前的口径，够用了
                let to = self.settings.showRemainingMode
                self.ui.animateRemainingModeTransition(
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
        
        NotificationCenter.default.publisher(for: .openSettings)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notification in
                let index = notification.userInfo?["tab"] as? Int ?? 0
                self?.openSettingsWindow(tab: SettingsTab(index: index))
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
    
    // MARK: - Settings Window
    
    @objc func openSettings() {
        openSettingsWindow(tab: .display)
    }

    @objc func openAccounts() {
        openSettingsWindow(tab: .accounts)
    }

    /// 切换账户
    /// - Parameter sender: 发送菜单项，representedObject 包含 Account 对象
    @objc func switchAccount(_ sender: NSMenuItem) {
        guard let account = sender.representedObject as? Account else {
            AppLog.error(.menuBar, "Account switch failed: the account details could not be read")
            return
        }

        settings.switchToAccount(account)
    }

    /// 切换 Codex 账户
    @objc func switchCodexAccount(_ sender: NSMenuItem) {
        guard let account = sender.representedObject as? Account else { return }
        settings.switchToCodexAccount(account)
    }

    /// 设置窗口的内容尺寸，与 SettingsView 的 .frame 保持一致
    private static let settingsWindowSize = NSSize(width: 500, height: 550)

    /// 打开设置窗口
    /// - Parameter tab: 要显示的标签页
    func openSettingsWindow(tab: SettingsTab) {
        if settingsWindow == nil {
            // 切换为 regular 模式，使应用显示在 Dock 中
            NSApp.setActivationPolicy(.regular)
            
            let settingsView = SettingsView(initialTab: tab)
            let hostingController = NSHostingController(rootView: settingsView)
            
            settingsWindow = NSWindow(
                contentViewController: hostingController
            )
            settingsWindow?.title = L.Window.settingsTitle
            settingsWindow?.styleMask = [.titled, .closable, .miniaturizable]

            // 尺寸在这里定死，和 SettingsView 的 .frame 一致。
            // 不这么做的话，窗口大小要等 SwiftUI 第一次布局完成才确定，
            // 而 center() 是按当前宽高算位置的：先按错误尺寸居中、再被改大，
            // 改大时 AppKit 固定左上角不动，窗口就会从中心偏出去。
            //
            // 这里也刻意不再用 setFrameAutosaveName：它会记住并恢复上次的位置，
            // 和下面每次都居中的行为互相打架，谁生效取决于时序
            settingsWindow?.setContentSize(Self.settingsWindowSize)

            let closeObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.willCloseNotification,
                object: settingsWindow,
                queue: .main
            ) { [weak self] _ in
                guard let self else { return }
                // Back to accessory mode (no Dock icon) once Settings closes
                NSApp.setActivationPolicy(.accessory)
                self.settingsWindow = nil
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
                object: settingsWindow,
                queue: .main
            ) { [weak self] _ in
                if self?.ui.popover.isShown == true {
                    self?.closePopover()
                }
            }
            settingsWindowObservers = [closeObserver, keyObserver]
        }

        // 先激活应用，再居中和显示窗口。
        // 这里刻意同步做完，不再延时：延时期间窗口尺寸、所在屏幕都可能变，
        // 位置就成了碰运气的事（曾出现过窗口贴在菜单栏下方的情况）
        NSApp.activate(ignoringOtherApps: true)

        if let window = settingsWindow {
            window.center()
            window.makeKeyAndOrderFront(nil)

            // 窗口成为 key 之后 SwiftUI 才会指派第一响应者，所以排一次异步把它清掉，
            // 否则账号页的别名输入框会被自动聚焦，一进来就带着光标和焦点环。
            // 用户点进去照样能编辑，只是不再抢初始焦点
            DispatchQueue.main.async {
                window.makeFirstResponder(nil)
            }
        }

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
