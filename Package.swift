// swift-tools-version: 5.9
//
// Lightweight SwiftPM package for unit-testing pure functions extracted from
// the Xcode app target. The .xcodeproj remains the authoritative app build;
// this manifest exists only so contributors can run:
//
//     swift test
//
// against pure-function helpers without spinning up Xcode. Targets reference
// existing source files in place via `path:` + `sources:` — no duplication,
// no drift. As more pure code is extracted into focused files, add it to the
// UsageBarCore target's `sources` and write tests in Tests/.
//
import PackageDescription

let package = Package(
    name: "UsageBarTests",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "UsageBarCore", targets: ["UsageBarCore"])
    ],
    targets: [
        .target(
            name: "UsageBarCore",
            path: "UsageBar",
            exclude: ["Resources"],
            sources: [
                "Models/ClaudeAPIResponseModels.swift",
                "Helpers/JWT.swift",
                "Models/MonitoringMode.swift",
                "Models/ProviderType.swift",
                "Helpers/SmartRefreshPolicy.swift",
                "Services/OAuthTokenCache.swift",
                "Services/KeychainManager.swift",
                "Helpers/SensitiveDataRedactor.swift",
                "Helpers/DiagnosticResponseClassifier.swift",
                "Helpers/LogFormatting.swift",
                "Helpers/AppLog.swift",
                "Helpers/ResetTimeChange.swift",
                "Helpers/NotificationDecisionEngine.swift",
                "Models/CodexUsageData.swift",
                "Models/GeminiUsageData.swift",
                "Models/CodexResetAnnouncement.swift",
                "Helpers/CodexAnnouncementFetchPolicy.swift",
                "Helpers/UsageFetchBackoffPolicy.swift",
                "Models/Account.swift",
                "Models/AccountTokenRotation.swift",
                "Models/CodexSessionTokenRotation.swift",
                "Models/ProviderAuthPath.swift",
                "Helpers/OAuthGrantFailure.swift",
                "Helpers/UsageDisplayMode.swift",
                "Helpers/NetworkCachePolicy.swift",
                "Helpers/UsagePaceGraphMath.swift"
            ]
        ),
        .testTarget(
            name: "UsageBarCoreTests",
            dependencies: ["UsageBarCore"],
            path: "Tests/UsageBarCoreTests"
        )
    ]
)
