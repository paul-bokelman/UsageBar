//
//  AboutPane.swift
//  UsageBar
//
//  Version, updates, links and credits.
//

import SwiftUI

struct AboutPane: View {
    @ObservedObject private var updater = AppUpdater.shared

    private static let repo = URL(string: "https://github.com/paul-bokelman/UsageBar")!

    var body: some View {
        Form {
            Section {
                header
            }

            Section {
                LabeledContent {
                    updateButton
                } label: {
                    Text(statusTitle)
                    if let detail = statusDetail {
                        Text(detail)
                    }
                }
                Toggle("Check for updates automatically", isOn: $updater.automaticallyChecks)
                Toggle(isOn: $updater.automaticallyInstalls) {
                    Text("Install updates automatically")
                    Text("Downloads in the background and installs when UsageBar quits")
                }
                .disabled(!updater.automaticallyChecks)
            } header: {
                Text("Updates")
            }

            Section {
                link("GitHub", systemImage: "chevron.left.forwardslash.chevron.right", Self.repo)
                link("Release Notes", systemImage: "doc.text", Self.repo.appending(path: "releases"))
                link("Report an Issue", systemImage: "exclamationmark.bubble", Self.repo.appending(path: "issues/new"))
            } footer: {
                Text("Based on [Usage4Claude](https://github.com/f-is-h/Usage4Claude) by f-is-h. MIT License.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
            }
        }
        .formStyle(.grouped)
        .animation(.default, value: updater.status)
    }

    private var header: some View {
        VStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 88, height: 88)
            VStack(spacing: 2) {
                Text("UsageBar")
                    .font(.title2.weight(.semibold))
                Text("Version \(AppUpdater.version)")
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    // MARK: - Update status

    private var statusTitle: String {
        switch updater.status {
        case .idle: updater.lastCheck == nil ? "Not checked yet" : "No updates found"
        case .upToDate: "UsageBar is up to date"
        case .checking: "Checking for updates…"
        case .available(let version): "UsageBar \(version) is available"
        case .failed: "Couldn't check for updates"
        }
    }

    private var statusDetail: String? {
        switch updater.status {
        case .failed(let message):
            return message
        case .checking, .available:
            return nil
        case .idle, .upToDate:
            guard let date = updater.lastCheck else { return nil }
            return "Last checked \(date.formatted(.relative(presentation: .named)))"
        }
    }

    @ViewBuilder
    private var updateButton: some View {
        switch updater.status {
        case .checking:
            ProgressView().controlSize(.small)
        case .available:
            Button("Install Update…") { updater.checkForUpdates() }
                .buttonStyle(.borderedProminent)
                .disabled(!updater.canCheckForUpdates)
        default:
            Button("Check Now") { updater.checkForUpdates() }
                .disabled(!updater.canCheckForUpdates)
        }
    }

    private func link(_ title: String, systemImage: String, _ url: URL) -> some View {
        Link(destination: url) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .frame(width: 22)
                Text(title)
                Spacer()
                Image(systemName: "arrow.up.right")
                    .imageScale(.small)
                    .foregroundStyle(.tertiary)
            }
            .foregroundStyle(.primary)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
