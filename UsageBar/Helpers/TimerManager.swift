//
//  TimerManager.swift
//  UsageBar
//

import Foundation

/// Named timers on the main run loop. Scheduling an existing name replaces it.
/// Main-thread only (the app is MainActor by default), so a plain dictionary is enough.
final class TimerManager {
    private var timers: [String: Timer] = [:]

    /// Schedules `block` after `interval`. Timers get 10% tolerance (max 30s) so macOS can
    /// coalesce wakeups; nothing here needs to fire to the second.
    func schedule(
        _ identifier: String,
        interval: TimeInterval,
        repeats: Bool = true,
        block: @escaping () -> Void
    ) {
        timers[identifier]?.invalidate()
        let timer = Timer(timeInterval: interval, repeats: repeats) { _ in block() }
        timer.tolerance = min(interval * 0.1, 30)
        RunLoop.main.add(timer, forMode: .common)
        timers[identifier] = timer
        AppLog.trace(.refresh, "Timer scheduled: \(identifier) (interval \(Int(interval))s, repeats: \(repeats))")
    }

    func invalidate(_ identifier: String) {
        timers.removeValue(forKey: identifier)?.invalidate()
    }

    func invalidateAll() {
        timers.values.forEach { $0.invalidate() }
        timers.removeAll()
    }

    deinit {
        timers.values.forEach { $0.invalidate() }
    }
}

// MARK: - Timer Identifiers

extension TimerManager {
    enum Identifier {
        static let mainRefresh = "mainRefresh"
        /// Reset verification: one refresh shortly after a window resets, per provider
        static func resetVerify(_ provider: ProviderType, _ step: Int) -> String {
            "resetVerify.\(provider.rawValue).\(step)"
        }
    }
}
