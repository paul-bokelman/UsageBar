//
//  TimeFormatHelper.swift
//  UsageBar
//

import Foundation

/// Formatting locale. UsageBar is English-only; formats follow en_US.
enum AppLocale {
    static let current = Locale(identifier: "en_US")
}

/// Reset-time formatting that honors the 12/24-hour preference.
///
/// Formatters are cached: the popover formats every row on each render. The cache is keyed by
/// the hour cycle and template, and the time zone is re-applied per call so a zone change
/// (travel) takes effect without a relaunch.
enum TimeFormatHelper {

    // MARK: - Formatting

    /// "14:30" or "2:30 PM"
    static func formatTimeOnly(_ date: Date) -> String {
        formatter(format: uses24HourFormat ? "HH:mm" : "h:mm a").string(from: date)
    }

    /// Date plus time, e.g. "Dec 25, 14:30" / "Dec 25, 2:30 PM" (date part from `dateTemplate`, e.g. "MMMd")
    static func formatDateTime(_ date: Date, dateTemplate: String) -> String {
        let template = uses24HourFormat ? "\(dateTemplate) HH:mm" : "\(dateTemplate) h:mm a"
        return formatter(template: template).string(from: date)
    }

    /// Date plus hour, e.g. "Dec 25 14:00" / "Dec 25 2 PM"
    static func formatDateHour(_ date: Date, dateTemplate: String) -> String {
        let day = formatter(format: "MMM d").string(from: date)
        let hour = formatter(format: uses24HourFormat ? "HH':00'" : "h a").string(from: date)
        return "\(day) \(hour)"
    }

    /// Date plus minute, e.g. "Dec 25 14:30" / "Dec 25 2:30 PM"
    static func formatDateMinute(_ date: Date, dateTemplate: String) -> String {
        "\(formatter(format: "MMM d").string(from: date)) \(formatTimeOnly(date))"
    }

    /// "Dec 25"
    static func formatMonthDay(_ date: Date) -> String {
        formatter(format: "MMM d").string(from: date)
    }

    // MARK: - Detection

    static var uses24HourFormat: Bool {
        switch UserSettings.shared.timeFormatPreference {
        case .system: return systemUses24HourFormat
        case .twelveHour: return false
        case .twentyFourHour: return true
        }
    }

    /// The Mac's own 12/24-hour setting (from the user's locale, not the app's en_US formatting locale)
    static var systemUses24HourFormat: Bool {
        !(DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? "").contains("a")
    }

    // MARK: - Cache

    private static var cache: [String: DateFormatter] = [:]

    private static func formatter(format: String) -> DateFormatter {
        cached("f:" + format) { $0.dateFormat = format }
    }

    private static func formatter(template: String) -> DateFormatter {
        cached("t:" + template) { $0.setLocalizedDateFormatFromTemplate(template) }
    }

    private static func cached(_ key: String, configure: (DateFormatter) -> Void) -> DateFormatter {
        let formatter: DateFormatter
        if let existing = cache[key] {
            formatter = existing
        } else {
            formatter = DateFormatter()
            formatter.locale = AppLocale.current
            configure(formatter)
            cache[key] = formatter
        }
        formatter.timeZone = .current
        return formatter
    }
}
