//
//  UsageBarApp.swift
//  UsageBar
//

import SwiftUI
import Combine

@main
struct UsageBarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menuBarManager: MenuBarManager!
    private let settings = UserSettings.shared
    private var cancellables = Set<AnyCancellable>()

    override init() {
        super.init()
        // Must run before anything touches URLSession.shared / URLCache
        NetworkCachePolicy.applyAtLaunch()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // First: decides whether the previous session ended abnormally before this one logs anything
        AppLog.startSession()

        NSApp.setActivationPolicy(.accessory)

        menuBarManager = MenuBarManager()
        #if DEBUG
        if DemoMode.isActive {
            menuBarManager.showDemoData()
            if DemoMode.checksForUpdates { AppUpdater.shared.start() }
            return
        }
        #endif
        menuBarManager.startRefreshing()
        AppUpdater.shared.start()
        // Gemini usage comes from Antigravity's sign-in; pick it up without a setup step
        GeminiAPIService.shared.autoConnectIfNeeded()

        if !settings.hasAnyValidCredentials {
            menuBarManager.openSettingsWindow(pane: .claude)
        }

        NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in
                self?.settings.syncLaunchAtLoginStatus()
            }
            .store(in: &cancellables)
    }

    /// Launching the app again (Spotlight, Finder) opens Settings, since there's no window to bring forward
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        menuBarManager.openSettingsWindow()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        menuBarManager?.cleanup()
        cancellables.removeAll()
        // Clean-exit marker; its absence on next launch means a crash or forced quit
        AppLog.endSession()
    }
}
