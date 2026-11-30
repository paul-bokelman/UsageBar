//
//  SettingsView.swift
//  UsageBar
//
//  Settings window root: a System Settings-style sidebar of panes.
//

import SwiftUI

struct SettingsView: View {
    @ObservedObject var data: DataRefreshManager
    weak var button: NSStatusBarButton?
    @AppStorage(SettingsPane.storageKey) private var pane: SettingsPane = .general

    var body: some View {
        NavigationSplitView {
            List(SettingsPane.allCases, selection: Binding<SettingsPane?>(get: { pane }, set: { if let new = $0 { pane = new } })) { pane in
                Label {
                    Text(pane.title)
                } icon: {
                    PaneIcon(pane: pane)
                }
                .tag(pane)
            }
            .toolbar(removing: .sidebarToggle)
            .navigationSplitViewColumnWidth(SettingsWindow.sidebarWidth)
        } detail: {
            Group {
                switch pane {
                case .general:
                    GeneralPane(data: data, button: button)
                case .claude, .codex, .gemini:
                    ProviderPane(provider: pane.provider!, data: data)
                        .id(pane)
                }
            }
            .navigationTitle(pane.title)
        }
        .background(WindowTitle(title: pane.title))
        .frame(width: SettingsWindow.size.width)
        .frame(minHeight: SettingsWindow.minHeight)
    }
}

/// NSHostingController doesn't bridge a split view's navigation title, so set the window's directly
private struct WindowTitle: NSViewRepresentable {
    let title: String

    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async { view.window?.title = title }
    }
}

enum SettingsWindow {
    static let sidebarWidth: CGFloat = 190
    static let size = NSSize(width: 680, height: 600)
    static let minHeight: CGFloat = 440
}
