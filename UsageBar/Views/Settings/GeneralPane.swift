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

            Section {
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
            } header: {
                Text("Menu Bar")
            } footer: {
                Text("Style, colors and the popover's graph are set per provider, in its own tab.")
                    .foregroundStyle(.secondary)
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

extension RingLayout {
    var shortName: String {
        switch self {
        case .separate: "Separate"
        case .concentric: "Two Rings"
        case .ringAndPie: "Ring + Pie"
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
