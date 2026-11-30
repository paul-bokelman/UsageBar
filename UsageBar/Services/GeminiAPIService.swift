//
//  GeminiAPIService.swift
//  UsageBar
//
//  Reads Gemini app usage (the Google AI plan's 5-hour and weekly compute limits).
//
//  There is no public API for this. The Gemini web app's usage page
//  (gemini.google.com/usage) loads it through a GraphQL persisted query whose
//  `query_signature` changes with every web deploy, so the request can't be
//  hard-coded. Instead UsageBar keeps a hidden WKWebView signed in to Google:
//
//  1. A user script hooks `window.fetch` and posts any GraphQL response that
//     contains `getUsageInfo` back to native code, along with the request URL.
//  2. The first refresh loads /usage; the page fires the query itself.
//  3. Later refreshes replay the captured request inside the same page (cheap,
//     same-origin, the page's own cookies). If that fails, the page reloads and
//     captures a fresh request, which also picks up a new deploy's signature.
//
//  The Google session lives in WKWebsiteDataStore.default(), shared with the
//  sign-in window. Only Google-domain cookies are ever touched here.
//

import Foundation
import WebKit

/// Gemini-specific fetch failures.
enum GeminiFetchError: LocalizedError, Equatable {
    /// No Google session (redirected to sign-in, or the page has no signed-in user).
    case signedOut
    /// Signed in, but the page never produced usage data (no Google AI plan, or the web app changed).
    case usageUnavailable
    /// The page didn't finish in time.
    case timedOut

    var errorDescription: String? {
        switch self {
        case .signedOut: return L.Usage.geminiSignedOut
        case .usageUnavailable: return L.Usage.geminiUnavailable
        case .timedOut: return L.Error.networkFailed
        }
    }
}

/// The signed-in Google identity, read from the Gemini page.
struct GeminiIdentity: Equatable {
    let email: String
}

@MainActor
final class GeminiAPIService: NSObject {

    static let shared = GeminiAPIService()

    static let usagePageURL = URL(string: "https://gemini.google.com/usage")!
    /// Google's sign-in, returning to the usage page so the hook captures the query right away.
    static let signInURL = URL(string: "https://accounts.google.com/ServiceLogin?continue=https%3A%2F%2Fgemini.google.com%2Fusage&hl=en")!

    /// Google blocks sign-in from user agents it considers embedded browsers; present as Safari.
    static let safariUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.5 Safari/605.1.15"

    static let messageHandlerName = "usageBarGemini"

    /// Injected at document start in the page world.
    static let hookScript = """
    (() => {
      if (window.__usageBarHooked) { return; }
      window.__usageBarHooked = true;
      const post = (message) => {
        try { window.webkit.messageHandlers.\(messageHandlerName).postMessage(message); } catch (e) {}
      };
      const originalFetch = window.fetch;
      window.fetch = async function(input, init) {
        let url = '';
        let replayInput = null;
        try {
          url = String((input && input.url) || input);
          // Keep the page's own request (headers included) so refreshes can replay it exactly
          if (url.indexOf('/graphql/') !== -1) {
            replayInput = (typeof Request !== 'undefined' && input instanceof Request) ? input.clone() : input;
          }
        } catch (e) {}
        const response = await originalFetch.apply(this, arguments);
        if (replayInput !== null) {
          response.clone().text().then((body) => {
            if (body.indexOf('getUsageInfo') !== -1) {
              window.__usageBarReplay = { input: replayInput, init: init };
              post({ kind: 'usage', url: url, body: body });
            }
          }).catch(() => {});
        }
        return response;
      };
    })();
    """

    /// Builds a configuration that shares Google cookies with the sign-in window and
    /// carries the usage hook. `handler` receives the hook's messages.
    static func makeConfiguration(messageHandler handler: WKScriptMessageHandler) -> WKWebViewConfiguration {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let controller = WKUserContentController()
        controller.addUserScript(WKUserScript(source: hookScript, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        controller.add(WeakScriptMessageHandler(handler), name: messageHandlerName)
        config.userContentController = controller
        return config
    }

    /// Reads the signed-in account from a loaded Gemini page. Nil when signed out.
    static func readIdentity(from webView: WKWebView) async -> GeminiIdentity? {
        let script = """
        const g = window.WIZ_global_data || {};
        return { signedIn: !!g.SNlM0e, email: (typeof g.oPEP7c === 'string') ? g.oPEP7c : '' };
        """
        guard let result = try? await webView.callAsyncJavaScript(script, contentWorld: .page) as? [String: Any],
              (result["signedIn"] as? Bool) == true else { return nil }
        let email = (result["email"] as? String) ?? ""
        return GeminiIdentity(email: email)
    }

    /// Whether a URL is Google's sign-in flow (i.e. the session is gone).
    static func isSignInURL(_ url: URL?) -> Bool {
        guard let host = url?.host?.lowercased() else { return false }
        return host == "accounts.google.com" || host.hasSuffix(".accounts.google.com")
    }

    // MARK: - State

    private var webView: WKWebView?
    /// Captured GraphQL request URL (relative or absolute) for cheap replays.
    private var capturedQueryURL: String?
    private var pendingCapture: CheckedContinuation<Result<GeminiUsageData, Error>, Never>?
    private var inFlight: Task<Result<GeminiUsageData, Error>, Never>?

    private let pageTimeout: TimeInterval = 30

    private override init() {}

    // MARK: - Public API

    /// Fetches Gemini usage. Completion is always called on the main thread.
    func fetchUsage(completion: @escaping (Result<GeminiUsageData, Error>) -> Void) {
        Task { @MainActor in
            completion(await fetchUsageResult())
        }
    }

    /// Async variant used by DataRefreshManager. Concurrent callers share one fetch.
    func fetchUsageResult() async -> Result<GeminiUsageData, Error> {
        #if DEBUG
        if UserSettings.shared.debugModeEnabled {
            return .success(Self.mockData())
        }
        #endif
        guard UserSettings.shared.hasValidGeminiCredentials else {
            return .failure(UsageError.noCredentials)
        }
        if let inFlight {
            return await inFlight.value
        }
        let task = Task { @MainActor [weak self] () -> Result<GeminiUsageData, Error> in
            guard let self else { return .failure(UsageError.requestCancelled) }
            return await self.performFetch()
        }
        inFlight = task
        let result = await task.value
        inFlight = nil
        return result
    }

    /// Drops the hidden page (e.g. after sign-out or an account change).
    func resetSession() {
        resolvePending(.failure(UsageError.requestCancelled))
        webView?.stopLoading()
        webView?.navigationDelegate = nil
        webView = nil
        capturedQueryURL = nil
    }

    /// Signs UsageBar out of Google by deleting Google cookies and site data from the shared store.
    func signOut() async {
        resetSession()
        let store = WKWebsiteDataStore.default()
        let records = await store.dataRecords(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes())
        let googleRecords = records.filter { Self.isGoogleDomain($0.displayName) }
        await store.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), for: googleRecords)
        AppLog.event(.auth, "Gemini sign-out cleared \(googleRecords.count) Google website data record(s)")
    }

    static func isGoogleDomain(_ domain: String) -> Bool {
        let d = domain.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        let roots = ["google.com", "gemini.google.com", "googleusercontent.com", "gstatic.com", "youtube.com"]
        return roots.contains { d == $0 || d.hasSuffix("." + $0) } || d.hasPrefix("google.")
    }

    // MARK: - Fetch

    private func performFetch() async -> Result<GeminiUsageData, Error> {
        // 1. Cheap path: replay the captured request in the already-loaded page
        if let webView, let url = capturedQueryURL, webView.url?.host == Self.usagePageURL.host {
            switch await replay(url: url, in: webView) {
            case .success(let data):
                return .success(data)
            case .failure(let error):
                if case GeminiFetchError.signedOut = error { return .failure(error) }
                AppLog.trace(.api, "Gemini usage replay failed (\(error.localizedDescription)); reloading the usage page")
            }
        }
        // 2. Load the usage page and let it fire the query
        return await loadUsagePage()
    }

    private func replay(url: String, in webView: WKWebView) async -> Result<GeminiUsageData, Error> {
        let script = """
        const replay = window.__usageBarReplay;
        let response;
        if (replay) {
          const input = (typeof Request !== 'undefined' && replay.input instanceof Request) ? replay.input.clone() : replay.input;
          response = await fetch(input, replay.init);
        } else {
          response = await fetch(queryURL, { credentials: 'include' });
        }
        return { status: response.status, body: await response.text() };
        """
        do {
            let raw = try await webView.callAsyncJavaScript(script, arguments: ["queryURL": url], contentWorld: .page)
            guard let result = raw as? [String: Any],
                  let status = (result["status"] as? NSNumber)?.intValue,
                  let body = result["body"] as? String else {
                return .failure(UsageError.decodingError)
            }
            if status == 401 || status == 403 { return .failure(GeminiFetchError.signedOut) }
            guard status == 200 else { return .failure(UsageError.httpError(statusCode: status)) }
            guard let info = GeminiUsageInfoResponse.extract(fromGraphQLBody: Data(body.utf8)) else {
                return .failure(GeminiFetchError.usageUnavailable)
            }
            return .success(info.toGeminiUsageData())
        } catch {
            return .failure(UsageError.networkError)
        }
    }

    private func loadUsagePage() async -> Result<GeminiUsageData, Error> {
        resolvePending(.failure(UsageError.requestCancelled))

        let webView = self.webView ?? makeHiddenWebView()
        self.webView = webView

        return await withCheckedContinuation { continuation in
            pendingCapture = continuation
            webView.load(URLRequest(url: Self.usagePageURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: pageTimeout))

            Task { @MainActor [weak self] in
                guard let self else { return }
                try? await Task.sleep(nanoseconds: UInt64(self.pageTimeout * 1_000_000_000))
                guard self.pendingCapture != nil else { return }
                // Distinguish "signed out" / "no usage data" from a slow network
                if Self.isSignInURL(webView.url) {
                    self.resolvePending(.failure(GeminiFetchError.signedOut))
                } else if webView.url?.host == Self.usagePageURL.host {
                    let identity = await Self.readIdentity(from: webView)
                    self.resolvePending(.failure(identity == nil ? GeminiFetchError.signedOut : GeminiFetchError.usageUnavailable))
                } else {
                    self.resolvePending(.failure(GeminiFetchError.timedOut))
                }
            }
        }
    }

    private func makeHiddenWebView() -> WKWebView {
        let frame = NSRect(x: 0, y: 0, width: 1024, height: 768)
        let webView = WKWebView(frame: frame, configuration: Self.makeConfiguration(messageHandler: self))
        webView.customUserAgent = Self.safariUserAgent
        webView.navigationDelegate = self

        // WebKit throttles pages that aren't in a visible window, and the usage page's own
        // scripts must run to issue the query. Host the view in a transparent window parked
        // far off-screen so it counts as visible without ever being seen or clickable.
        let window = hostWindow ?? {
            let w = NSWindow(contentRect: NSRect(x: -20_000, y: -20_000, width: frame.width, height: frame.height),
                             styleMask: [.borderless], backing: .buffered, defer: false)
            w.isReleasedWhenClosed = false
            w.alphaValue = 0
            w.ignoresMouseEvents = true
            w.hasShadow = false
            w.collectionBehavior = [.transient, .ignoresCycle, .stationary]
            return w
        }()
        window.contentView = webView
        window.orderFrontRegardless()
        hostWindow = window
        return webView
    }

    private var hostWindow: NSWindow?

    private func resolvePending(_ result: Result<GeminiUsageData, Error>) {
        guard let continuation = pendingCapture else { return }
        pendingCapture = nil
        continuation.resume(returning: result)
    }

    // MARK: - Mock

    #if DEBUG
    static func mockData() -> GeminiUsageData {
        let settings = UserSettings.shared
        return GeminiUsageData(
            fiveHour: .init(percentage: settings.debugCodexPrimaryPercentage, resetsAt: Date().addingTimeInterval(2.5 * 3600)),
            weekly: .init(percentage: settings.debugCodexSecondaryPercentage, resetsAt: Date().addingTimeInterval(3.2 * 86400)),
            subscriptionTier: "TIER1",
            usesOverageCredits: false
        )
    }
    #endif
}

// MARK: - Script messages

extension GeminiAPIService: WKScriptMessageHandler {
    nonisolated func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any],
              body["kind"] as? String == "usage",
              let payload = body["body"] as? String else { return }
        let url = body["url"] as? String
        MainActor.assumeIsolated {
            guard let info = GeminiUsageInfoResponse.extract(fromGraphQLBody: Data(payload.utf8)) else { return }
            if let url { self.capturedQueryURL = url }
            self.resolvePending(.success(info.toGeminiUsageData()))
        }
    }
}

// MARK: - Navigation

extension GeminiAPIService: WKNavigationDelegate {
    nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        MainActor.assumeIsolated {
            guard webView === self.webView, self.pendingCapture != nil else { return }
            if Self.isSignInURL(webView.url) {
                AppLog.warning(.auth, "Gemini usage page redirected to Google sign-in; session is gone")
                self.resolvePending(.failure(GeminiFetchError.signedOut))
            }
        }
    }

    nonisolated func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        MainActor.assumeIsolated { self.handleNavigationFailure(webView, error) }
    }

    nonisolated func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        MainActor.assumeIsolated { self.handleNavigationFailure(webView, error) }
    }

    private func handleNavigationFailure(_ webView: WKWebView, _ error: Error) {
        guard webView === self.webView else { return }
        if (error as? URLError)?.code == .cancelled || (error as NSError).code == NSURLErrorCancelled { return }
        AppLog.warning(.api, "Gemini usage page failed to load: \(error.localizedDescription)")
        resolvePending(.failure(UsageError.networkError))
    }
}

// MARK: - UsageProvider

extension GeminiAPIService: UsageProvider {
    var providerType: ProviderType { .gemini }

    func cancelAllRequests() {
        // Fetches are single-flight and self-timing; nothing to cancel eagerly.
    }
}

// MARK: - Weak message handler

/// WKUserContentController retains its handlers; this breaks the cycle with long-lived owners.
final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    private weak var target: WKScriptMessageHandler?

    init(_ target: WKScriptMessageHandler) {
        self.target = target
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}
