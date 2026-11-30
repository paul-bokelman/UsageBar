//
//  GeneralPane.swift
//  UsageBar
//
//  Menu bar look, popover graph, refresh cadence and login item.
//

import Combine
import ServiceManagement
import SwiftUI

struct GeneralPane: View {
    @ObservedObject var data: DataRefreshManager
    weak var button: NSStatusBarButton?
    @ObservedObject private var settings = UserSettings.shared
    @State private var confirmingReset = false
    @State private var launchError: String?

    var body: some View {
        Form {
            Section {
                MenuBarPreview(data: data, button: button)
                    .listRowInsets(EdgeInsets())
            }

            Section("Menu Bar") {
                LabeledContent("Style") {
                    ThumbnailPicker(selection: $settings.iconStyleMode, options: IconStyleMode.allCases, title: \.shortName) { style in
                        MenuBarIconImage(data: data, overrides: .init(style: style, size: .large), singleProvider: true, button: button)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(menuBarBackdrop)
                            .clipShape(.rect(cornerRadius: 8))
                    }
                }
                LabeledContent("Show") {
                    ThumbnailPicker(selection: $settings.iconDisplayMode, options: [.percentageOnly, .both, .iconOnly], title: \.shortName) { content in
                        MenuBarIconImage(data: data, overrides: .init(content: content, size: .large), singleProvider: true, button: button)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(menuBarBackdrop)
                            .clipShape(.rect(cornerRadius: 8))
                    }
                }
                LabeledContent("Size") {
                    Slider(value: iconSizeStep, in: 0...Double(MenuBarIconSize.allCases.count - 1), step: 1) {
                        Text("Size")
                    } minimumValueLabel: {
                        Image(systemName: "circle.dashed").imageScale(.small)
                    } maximumValueLabel: {
                        Image(systemName: "circle.dashed").imageScale(.large)
                    }
                    .labelsHidden()
                    .frame(width: 232)
                }
            }

            Section("Popover") {
                LabeledContent("Graph") {
                    ThumbnailPicker(selection: $settings.graphDisplayType, options: GraphDisplayType.allCases, title: \.shortName) { type in
                        GraphThumbnail(type: type)
                    }
                }
                if settings.graphDisplayType == .pace {
                    Toggle(isOn: $settings.paceGraphWeekdaysOnly) {
                        Text("Weekdays only")
                        Text("Weekends don't count toward weekly pace")
                    }
                }
                Toggle(isOn: $settings.showRemainingMode) {
                    Text("Show remaining")
                    Text("Fill with what's left, not what's used")
                }
                Toggle(isOn: $settings.popoverShowsAllLimits) {
                    Text("Include hidden limits")
                    Text("List limits even when they're off in the menu bar")
                }
            }

            Section {
                Picker("Refresh", selection: refreshChoice) {
                    Text("Automatically").tag(0)
                    Divider()
                    ForEach(RefreshInterval.allCases, id: \.rawValue) { interval in
                        Text(interval.everyName).tag(interval.rawValue)
                    }
                }
            } footer: {
                if settings.refreshMode == .smart {
                    Text("Checks every minute while usage is moving and backs off when it's idle.")
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Toggle("Open at login", isOn: $settings.launchAtLogin)
            } footer: {
                if settings.launchAtLoginStatus == .requiresApproval {
                    HStack {
                        Label("Needs approval in Login Items", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Spacer()
                        Button("Open Login Items…") { SMAppService.openSystemSettingsLoginItems() }
                            .controlSize(.small)
                    }
                }
            }

            HStack {
                Button("Quit UsageBar") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
                Spacer()
                Button("Restore Defaults…") { confirmingReset = true }
            }
            .listRowBackground(Color.clear)
        }
        .formStyle(.grouped)
        .animation(.default, value: settings.graphDisplayType)
        .onAppear { settings.syncLaunchAtLoginStatus() }
        .onReceive(NotificationCenter.default.publisher(for: .launchAtLoginError).receive(on: DispatchQueue.main)) { note in
            launchError = (note.userInfo?["error"] as? Error)?.localizedDescription ?? "Unknown error"
        }
        .alert("Couldn't change Open at Login", isPresented: Binding(get: { launchError != nil }, set: { if !$0 { launchError = nil } })) {
            Button("OK") {}
        } message: {
            Text(launchError ?? "")
        }
        .confirmationDialog("Restore default settings?", isPresented: $confirmingReset) {
            Button("Restore Defaults", role: .destructive) { settings.resetToDefaults() }
        } message: {
            Text("Accounts stay signed in.")
        }
    }

    /// Thumbnails sit on the same tint as the preview's menu bar so colors read the same
    private var menuBarBackdrop: Color {
        UsageColorScheme.isDarkMode(for: button)
            ? Color(red: 0.16, green: 0.16, blue: 0.30)
            : Color(red: 0.78, green: 0.80, blue: 1.0)
    }

    private var iconSizeStep: Binding<Double> {
        Binding(
            get: { Double(MenuBarIconSize.allCases.firstIndex(of: settings.menuBarIconSize) ?? 1) },
            set: { settings.menuBarIconSize = MenuBarIconSize.allCases[Int($0.rounded())] }
        )
    }

    /// One menu for both refresh settings: 0 means smart, anything else is the fixed interval
    private var refreshChoice: Binding<Int> {
        Binding(
            get: { settings.refreshMode == .smart ? 0 : settings.refreshInterval },
            set: { choice in
                if choice == 0 {
                    settings.refreshMode = .smart
                } else {
                    settings.refreshInterval = choice
                    settings.refreshMode = .fixed
                }
            }
        )
    }
}

// MARK: - Short Names

extension IconStyleMode {
    var shortName: String {
        switch self {
        case .colorTranslucent: "Color"
        case .colorWithBackground: "Tinted"
        case .monochrome: "Mono"
        }
    }
}

extension IconDisplayMode {
    var shortName: String {
        switch self {
        case .percentageOnly: "Usage"
        case .both: "Logo + Usage"
        case .iconOnly: "Logo"
        case .none: "Hidden"
        }
    }
}

extension GraphDisplayType {
    var shortName: String {
        switch self {
        case .ring: "Rings"
        case .pace: "Pace"
        }
    }
}

extension RefreshInterval {
    var everyName: String {
        switch self {
        case .oneMinute: "Every minute"
        case .threeMinutes: "Every 3 minutes"
        case .fiveMinutes: "Every 5 minutes"
        case .tenMinutes: "Every 10 minutes"
        }
    }
}
