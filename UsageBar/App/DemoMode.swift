//
//  DemoMode.swift
//  UsageBar
//
//  DEBUG-only sample data for README screenshots (see scripts/render-screenshots.sh).
//  Launch a Debug build with `-demo` and the app shows all three providers with fixed sample
//  usage, never touches the network, and never opens Settings on its own.
//  `-demoPopover` also opens the popover once the icon is up; `-demoUpdates` runs the Sparkle
//  updater as usual (for testing updates without touching real accounts or the Keychain).
//

#if DEBUG
import Foundation

enum DemoMode {
    static let isActive = ProcessInfo.processInfo.arguments.contains("-demo")
    static let opensPopover = ProcessInfo.processInfo.arguments.contains("-demoPopover")
    static let checksForUpdates = ProcessInfo.processInfo.arguments.contains("-demoUpdates")

    private static func resets(in hours: Double) -> Date {
        Date().addingTimeInterval(hours * 3600)
    }

    static var claude: UsageData {
        UsageData(
            fiveHour: .init(percentage: 72, resetsAt: resets(in: 1.6)),
            sevenDay: .init(percentage: 46, resetsAt: resets(in: 74)),
            weeklyModels: [
                .init(modelName: "Opus", limit: .init(percentage: 38, resetsAt: resets(in: 74))),
                .init(modelName: "Sonnet", limit: .init(percentage: 21, resetsAt: resets(in: 74))),
            ],
            extraUsage: nil
        )
    }

    static var codex: CodexUsageData {
        CodexUsageData(
            primary: .init(percentage: 34, resetsAt: resets(in: 3.2)),
            secondary: .init(percentage: 58, resetsAt: resets(in: 101)),
            extraUsage: nil
        )
    }

    static var gemini: GeminiUsageData {
        GeminiUsageData(
            fiveHour: .init(percentage: 18, resetsAt: resets(in: 4.1)),
            weekly: .init(percentage: 29, resetsAt: resets(in: 122)),
            thirdPartyFiveHour: nil,
            thirdPartyWeekly: nil
        )
    }
}
#endif
