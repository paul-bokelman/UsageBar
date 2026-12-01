//
//  AppUpdater.swift
//  UsageBar
//
//  In-app updates through Sparkle. The feed (SUFeedURL) and EdDSA public key live in
//  Config/Info.plist; scripts/release.sh signs each DMG and adds it to appcast.xml.
//
//  UsageBar is a menu bar app, so a scheduled check that finds an update doesn't throw a window
//  in front of whatever the user is doing (Sparkle's "gentle reminders"): the popover's gear gets
//  a dot and Settings › About offers the update. Checking by hand shows Sparkle's window at once.
//

import Combine
import Sparkle
import SwiftUI

final class AppUpdater: NSObject, ObservableObject {
    static let shared = AppUpdater()

    enum Status: Equatable {
        /// Nothing checked yet this session
        case idle
        case checking
        case upToDate
        case available(version: String)
        case failed(String)
    }

    @Published private(set) var status: Status = .idle
    @Published private(set) var canCheckForUpdates = false
    @Published private(set) var lastCheck: Date?
    /// A background check found an update the user hasn't looked at yet
    @Published private(set) var hasPendingUpdate = false

    @Published var automaticallyChecks: Bool {
        didSet { controller.updater.automaticallyChecksForUpdates = automaticallyChecks }
    }
    @Published var automaticallyInstalls: Bool {
        didSet { controller.updater.automaticallyDownloadsUpdates = automaticallyInstalls }
    }

    private var controller: SPUStandardUpdaterController!
    private var cancellables = Set<AnyCancellable>()

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
    }

    private override init() {
        automaticallyChecks = true
        automaticallyInstalls = false
        super.init()
        controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: self)
        let updater = controller.updater
        automaticallyChecks = updater.automaticallyChecksForUpdates
        automaticallyInstalls = updater.automaticallyDownloadsUpdates
        lastCheck = updater.lastUpdateCheckDate
        updater.publisher(for: \.canCheckForUpdates)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.canCheckForUpdates = $0 }
            .store(in: &cancellables)
    }

    /// Called once at launch; from then on Sparkle runs its scheduled checks
    func start() {
        controller.startUpdater()
    }

    /// User-initiated check: Sparkle shows its window with the result
    func checkForUpdates() {
        status = .checking
        NSApp.activate()
        controller.checkForUpdates(nil)
    }
}

// MARK: - SPUUpdaterDelegate

extension AppUpdater: @MainActor SPUUpdaterDelegate {
    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        status = .available(version: item.displayVersionString)
    }

    func updaterDidNotFindUpdate(_ updater: SPUUpdater) {
        status = .upToDate
    }

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: (any Error)?) {
        lastCheck = updater.lastUpdateCheckDate
        if let error = error as NSError?,
           error.domain == SUSparkleErrorDomain,
           error.code != Int(SUError.noUpdateError.rawValue),
           error.code != Int(SUError.installationCanceledError.rawValue) {
            status = .failed(error.localizedDescription)
        } else if status == .checking {
            status = .upToDate
        }
    }
}

// MARK: - SPUStandardUserDriverDelegate

extension AppUpdater: @MainActor SPUStandardUserDriverDelegate {
    var supportsGentleScheduledUpdateReminders: Bool { true }

    /// Let Sparkle show a scheduled update right away only when UsageBar already has focus
    /// (e.g. Settings is open); otherwise just badge the gear
    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool {
        immediateFocus
    }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        status = .available(version: update.displayVersionString)
        if !handleShowingUpdate && !state.userInitiated {
            hasPendingUpdate = true
        }
    }

    func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) {
        hasPendingUpdate = false
    }

    func standardUserDriverWillFinishUpdateSession() {
        hasPendingUpdate = false
    }
}
