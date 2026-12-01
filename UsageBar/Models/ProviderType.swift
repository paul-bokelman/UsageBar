//
//  ProviderType.swift
//  UsageBar
//

import Foundation

enum ProviderType: String, Codable, CaseIterable, Hashable {
    case claude
    case codex
    case gemini

    var displayName: String {
        switch self {
        case .claude: return "Claude"
        case .codex: return "Codex"
        case .gemini: return "Gemini"
        }
    }
}
