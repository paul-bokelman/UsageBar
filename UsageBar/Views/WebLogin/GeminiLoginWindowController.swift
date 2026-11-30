//
//  GeminiLoginWindowController.swift
//  UsageBar
//
//  Google sign-in for Gemini usage. Google has no OAuth path that exposes the
//  Gemini app's usage, so the user signs in to Google in an embedded WebKit view
//  that shares UsageBar's cookie store with the hidden usage page. Sign-in is
//  confirmed when the Gemini usage page itself returns usage data.
//

import AppKit
import Combine
import SwiftUI
import WebKit

@MainActor
final class GeminiLoginWindowController: NSObject {

    enum Phase: Equatable {
        case signingIn
        case verifying
        case noUsage
        case failed(String)
    }

    private(set) var window: NSWindow?
    private var webView: WKWebView?
    private let status = GeminiLoginStatus()
    private var onAccountCreated: ((Account) -> Void)?
    private var noUsageTask: Task<Void, Never>?
    private var finished = false

    init(onAccountCreated: ((Account) -> Void)?) {
        self.onAccountCreated = onAccountCreated
        super.init()
    }

    func show() -> NSWindow {
        let config = GeminiAPIService.makeConfiguration(messageHandler: self)
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.customUserAgent = GeminiAPIService.safariUserAgent
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        self.webView = webView

        let statusBar = NSHostingView(rootView: GeminiLoginStatusBar(status: status))
        statusBar.translatesAutoresizingMaskIntoConstraints = false
        webView.translatesAutoresizingMaskIntoConstraints = false

        let container = NSView()
        container.addSubview(statusBar)
        container.addSubview(webView)
        NSLayoutConstraint.activate([
            statusBar.topAnchor.constraint(equalTo: container.topAnchor),
            statusBar.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            statusBar.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            webView.topAnchor.constraint(equalTo: statusBar.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 720),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = L.WebLogin.geminiWindowTitle
        window.contentView = container
        window.minSize = NSSize(width: 420, height: 520)
        window.isReleasedWhenClosed = false
        window.center()
        self.window = window

        // The hidden usage page may be mid-load on the same cookie store; let it start over afterwards
        GeminiAPIService.shared.resetSession()
        webView.load(URLRequest(url: GeminiAPIService.signInURL))
        return window
    }

    func close() {
        noUsageTask?.cancel()
        webView?.stopLoading()
        webView?.navigationDelegate = nil
        webView?.uiDelegate = nil
        webView = nil
        window?.close()
        window = nil
    }

    // MARK: - Flow

    private func handleUsageCaptured(_ body: String) {
        guard !finished, let webView else { return }
        guard GeminiUsageInfoResponse.extract(fromGraphQLBody: Data(body.utf8)) != nil else { return }
        finished = true
        noUsageTask?.cancel()
        status.phase = .verifying

        Task { @MainActor [weak self] in
            guard let self else { return }
            let identity = await GeminiAPIService.readIdentity(from: webView)
            let email = identity?.email ?? ""
            let name = email.isEmpty ? "Google" : email
            let account = Account(
                sessionKey: "google-web-session",
                organizationId: email.isEmpty ? "google" : email,
                organizationName: name,
                provider: .gemini
            )
            let stored = UserSettings.shared.setGeminiAccount(account)
            AppLog.event(.auth, "Gemini sign-in completed")
            self.onAccountCreated?(stored)
            WebLoginWindowManager.shared.closeGeminiLoginWindow()
        }
    }

    /// Once the Gemini app is reached, give the usage query a moment; if it never comes the
    /// account most likely has no Google AI plan with usage limits.
    private func armNoUsageTimer() {
        guard noUsageTask == nil, !finished else { return }
        status.phase = .verifying
        noUsageTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 20 * 1_000_000_000)
            guard !Task.isCancelled, let self, !self.finished else { return }
            self.status.phase = .noUsage
        }
    }
}

// MARK: - Script messages

extension GeminiLoginWindowController: WKScriptMessageHandler {
    nonisolated func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any],
              body["kind"] as? String == "usage",
              let payload = body["body"] as? String else { return }
        MainActor.assumeIsolated {
            self.handleUsageCaptured(payload)
        }
    }
}

// MARK: - Navigation

extension GeminiLoginWindowController: WKNavigationDelegate {
    nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        MainActor.assumeIsolated {
            guard let url = webView.url else { return }
            if url.host == GeminiAPIService.usagePageURL.host {
                if url.path != GeminiAPIService.usagePageURL.path {
                    // Signed in but landed elsewhere in the Gemini app: go to the usage page
                    webView.load(URLRequest(url: GeminiAPIService.usagePageURL))
                } else {
                    self.armNoUsageTimer()
                }
            } else if GeminiAPIService.isSignInURL(url) {
                self.status.phase = .signingIn
            }
        }
    }

    nonisolated func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let nsError = error as NSError
        guard nsError.code != NSURLErrorCancelled else { return }
        let description = error.localizedDescription
        MainActor.assumeIsolated {
            self.status.phase = .failed(description)
        }
    }
}

// MARK: - Popups

extension GeminiLoginWindowController: WKUIDelegate {
    /// Google opens some steps (account chooser, passkeys help) as new windows; keep them in this view.
    nonisolated func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                             for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
        }
        return nil
    }
}

// MARK: - Status bar

@MainActor
final class GeminiLoginStatus: ObservableObject {
    @Published var phase: GeminiLoginWindowController.Phase = .signingIn
}

struct GeminiLoginStatusBar: View {
    @ObservedObject var status: GeminiLoginStatus

    var body: some View {
        HStack(spacing: 8) {
            Image(nsImage: ImageHelper.createGeminiIcon(size: 16, isTemplate: false))
                .resizable()
                .frame(width: 16, height: 16)
            switch status.phase {
            case .signingIn:
                Text(L.WebLogin.geminiWaitingForLogin)
            case .verifying:
                ProgressView().controlSize(.small)
                Text(L.WebLogin.geminiVerifying)
            case .noUsage:
                Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.orange)
                Text(L.WebLogin.geminiNoUsage)
            case .failed(let message):
                Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.orange)
                Text(message)
            }
            Spacer(minLength: 0)
        }
        .font(.system(size: 12))
        .foregroundColor(.secondary)
        .lineLimit(2)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
