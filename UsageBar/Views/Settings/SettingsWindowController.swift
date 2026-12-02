//
//  SettingsWindowController.swift
//  UsageBar
//
//  Settings window: native toolbar tabs (General, one per provider, About), like Safari or Mail.
//  The window resizes to each pane, keeps no OK/Apply buttons, and reopens on the last pane.
//

import SwiftUI

final class SettingsTabsController: NSTabViewController {

    init(data: DataRefreshManager, button: NSStatusBarButton?) {
        super.init(nibName: nil, bundle: nil)
        tabStyle = .toolbar
        canPropagateSelectedChildViewControllerTitle = true
        // No crossfade: panes swap instantly, like Safari and Mail
        transitionOptions = [.allowUserInteraction]

        for pane in SettingsPane.allCases {
            let host = NSHostingController(rootView: SettingsPaneView(pane: pane, data: data, button: button))
            host.sizingOptions = .preferredContentSize
            host.title = pane.title
            // Lay each pane out now so its size is known before it is first shown; otherwise
            // the window resizes to a stale size on switch and then jumps to the right one
            host.view.layoutSubtreeIfNeeded()
            let item = NSTabViewItem(viewController: host)
            item.label = pane.title
            item.image = pane.image
            item.identifier = pane.rawValue
            addTabViewItem(item)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidAppear() {
        super.viewDidAppear()
        // Icons only; the window title already names the pane
        view.window?.toolbar?.displayMode = .iconOnly
    }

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

/// One pane at the window's fixed width. Short panes (About, a provider before sign-in) size to
/// their content; General and connected providers outgrow a laptop screen, so they get a fixed height and scroll.
private struct SettingsPaneView: View {
    static let width: CGFloat = 520
    static let maxHeight: CGFloat = 620

    let pane: SettingsPane
    @ObservedObject var data: DataRefreshManager
    weak var button: NSStatusBarButton?
    @ObservedObject private var settings = UserSettings.shared

    var body: some View {
        if let provider = pane.provider {
            if settings.hasAccounts(for: provider) {
                ProviderPane(provider: provider, data: data, button: button)
                    .frame(width: Self.width, height: Self.maxHeight)
            } else {
                ProviderPane(provider: provider, data: data, button: button)
                    .scrollDisabled(true)
                    .frame(width: Self.width)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else if pane == .about {
            AboutPane()
                .scrollDisabled(true)
                .frame(width: Self.width)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            GeneralPane(data: data, button: button)
                .frame(width: Self.width, height: Self.maxHeight)
        }
    }
}
