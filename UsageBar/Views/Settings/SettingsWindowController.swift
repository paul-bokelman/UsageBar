//
//  SettingsWindowController.swift
//  UsageBar
//
//  Settings window: native toolbar tabs (General plus one per provider), like Safari or Mail.
//  The window resizes to each pane, keeps no OK/Apply buttons, and reopens on the last pane.
//

import SwiftUI

final class SettingsTabsController: NSTabViewController {

    init(data: DataRefreshManager, button: NSStatusBarButton?) {
        super.init(nibName: nil, bundle: nil)
        tabStyle = .toolbar
        canPropagateSelectedChildViewControllerTitle = true
        transitionOptions = [.crossfade, .allowUserInteraction]

        for pane in SettingsPane.allCases {
            let host = NSHostingController(rootView: SettingsPaneView(pane: pane, data: data, button: button))
            host.sizingOptions = .preferredContentSize
            host.title = pane.title
            let item = NSTabViewItem(viewController: host)
            item.label = pane.title
            item.image = pane.image
            item.identifier = pane.rawValue
            addTabViewItem(item)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func select(_ pane: SettingsPane) {
        if let index = SettingsPane.allCases.firstIndex(of: pane) {
            selectedTabViewItemIndex = index
        }
    }

    override func tabView(_ tabView: NSTabView, didSelect item: NSTabViewItem?) {
        super.tabView(tabView, didSelect: item)
        if let id = item?.identifier as? String {
            UserDefaults.standard.set(id, forKey: SettingsPane.storageKey)
        }
    }
}

/// One pane at the window's fixed width; its height follows the content
private struct SettingsPaneView: View {
    let pane: SettingsPane
    @ObservedObject var data: DataRefreshManager
    weak var button: NSStatusBarButton?

    var body: some View {
        Group {
            if let provider = pane.provider {
                ProviderPane(provider: provider, data: data)
            } else {
                GeneralPane(data: data, button: button)
            }
        }
        .scrollDisabled(true)
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
    }
}
