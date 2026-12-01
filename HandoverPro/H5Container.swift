import Combine
import Network
import ObjectiveC
import SwiftUI
import WebKit

enum H5BridgeScript {
    static func install(appAgent: String) -> String {
        let literal = (try? JSONEncoder().encode(appAgent)).flatMap { String(data: $0, encoding: .utf8) } ?? "\"\""
        let channel = (try? JSONEncoder().encode(BridgeConfig.downloadChannel)).flatMap { String(data: $0, encoding: .utf8) } ?? "\"tconios\""
        let h5Host = (try? JSONEncoder().encode(BridgeConfig.appH5.host ?? "")).flatMap { String(data: $0, encoding: .utf8) } ?? "\"\""
        return """
        window.__APP_AGENT__ = \(literal);
        window.__DOWNLOAD_CHANNEL__ = \(channel);
        window.__APP_H5_HOST__ = \(h5Host);
        (function () {
          var header = window.__APP_AGENT__;
          var channel = window.__DOWNLOAD_CHANNEL__ || "tconios";
          function currentHeader() { return window.__APP_AGENT__ || header; }
          function keepPageAgent() {
            var host = (location.hostname || "").toLowerCase();
            var appHost = String(window.__APP_H5_HOST__ || "").toLowerCase();
            return appHost.length > 0 && host === appHost;
          }
          if (!header || window.__APP_AGENT_INSTALLED__) return;
          window.__APP_AGENT_INSTALLED__ = true;
          function needsAgent(url) {
            var parsed;
            try { parsed = new URL(String(url), window.location.href); }
            catch (e) { return false; }
            var host = parsed.hostname.toLowerCase();
            var path = parsed.pathname.toLowerCase();
            if (path.indexOf("/cdn-cgi/") !== -1) return false;
            if (/\\.(wasm|js|mjs|css|png|jpe?g|gif|webp|svg|ico|ttf|otf|woff2?|map|json)$/.test(path)) return false;
            if (host.indexOf("gstatic.com") !== -1 || host.indexOf("googleapis.com") !== -1 || host.indexOf("google.com") !== -1 || host.indexOf("cloudflare") !== -1) return false;
            return host.indexOf("emberlly") !== -1 || host.indexOf("futureme") !== -1 || host.indexOf("diycutlist") !== -1 || host.indexOf("traceonapp") !== -1;
          }
          if (window.fetch) {
            var originalFetch = window.fetch;
            window.fetch = function (input, init) {
              var options = init ? Object.assign({}, init) : {};
              var headers = new Headers(options.headers || (input && input.headers) || undefined);
              var url = typeof input === "string" ? input : (input && input.url) || "";
              if (needsAgent(url) && !keepPageAgent()) {
                if (!headers.has("App-Agent")) headers.set("App-Agent", currentHeader());
                if (!headers.has("DownLoadChannel")) headers.set("DownLoadChannel", channel);
              }
              options.headers = headers;
              if (needsAgent(url)) logRequest("fetch", url, headers);
              return originalFetch.call(this, input, options).then(function (response) {
                if (String(url).indexOf("getGrayInfo") === -1) return response;
                response.clone().text().then(function (body) {
                  var text = "getGrayInfo " + response.status + "\\n" + body;
                  console.log(text);
                  try { window.webkit.messageHandlers.AppAgentLog.postMessage(text); } catch (e) {}
                }).catch(function () {});
                return response;
              }, function (error) {
                var text = "fetch failed " + url + "\\n" + error;
                console.log(text);
                try { window.webkit.messageHandlers.AppAgentLog.postMessage(text); } catch (e) {}
                throw error;
              });
            };
          }
          var originalOpen = XMLHttpRequest.prototype.open;
          var originalSend = XMLHttpRequest.prototype.send;
          var originalSetRequestHeader = XMLHttpRequest.prototype.setRequestHeader;
          XMLHttpRequest.prototype.open = function (method, url) {
            this.__requestURL = url;
            this.__needsAppAgent = needsAgent(url);
            return originalOpen.apply(this, arguments);
          };
          XMLHttpRequest.prototype.setRequestHeader = function (name, value) {
            var key = String(name).toLowerCase();
            if (key === "app-agent") this.__pageAgent = value;
            if (key === "downloadchannel") this.__pageChannel = value;
            if (!keepPageAgent() && this.__needsAppAgent && (key === "app-agent" || key === "downloadchannel")) return;
            return originalSetRequestHeader.apply(this, arguments);
          };
          XMLHttpRequest.prototype.send = function () {
            if (this.__needsAppAgent && !keepPageAgent()) {
              try { originalSetRequestHeader.call(this, "App-Agent", currentHeader()); } catch (e) {}
              try { originalSetRequestHeader.call(this, "DownLoadChannel", channel); } catch (e) {}
              logRequest("xhr", this.__requestURL || "", new Headers({
                "App-Agent": currentHeader(),
                "DownLoadChannel": channel
              }));
            } else if (this.__needsAppAgent) {
              logRequest("xhr", this.__requestURL || "", new Headers({
                "App-Agent": this.__pageAgent || "",
                "DownLoadChannel": this.__pageChannel || ""
              }));
            }
            this.__needsAppAgent = false;
            return originalSend.apply(this, arguments);
          };
          function logRequest(kind, url, headers) {
            var lines = [kind + " " + url];
            headers.forEach(function (value, key) { lines.push(key + ": " + value); });
            var text = lines.join("\\n");
            console.log(text);
            try { window.webkit.messageHandlers.AppAgentLog.postMessage(text); } catch (e) {}
          }
        })();
        window.flutter_inappwebview = window.flutter_inappwebview || {
          callHandler: function (handlerName) {
            var args = Array.prototype.slice.call(arguments, 1);
            try {
              window.webkit.messageHandlers.NaviveAppHandle.postMessage({
                handlerName: handlerName,
                args: args
              });
            } catch (e) {}
          }
        };
        """
    }
}

final class H5BridgeModel: ObservableObject {
    @Published private(set) var ready = false
    @Published private(set) var pageLoaded = false
    @Published private(set) var showsContinue = false
    @Published private(set) var openShell = false
    let emitter = BridgeEmitter()
    private let apple = AppleLoginBridge()
    private var pushTask: Task<Void, Never>?

    init() {
        emitter.onReady = { [weak self] in
            self?.ready = true
        }
    }

    func attach(_ webView: WKWebView) {
        emitter.webView = webView
        // v1 does not observe the App Store payment queue.
        // PurchaseBridge.shared.start(emitter: emitter)
    }

    func updateLocation(_ url: URL?) {
        showsContinue = BridgeConfig.isGoogleDocument(url)
    }

    func markDocumentFinished(_ url: URL?) {
        pageLoaded = true
        if BridgeConfig.isGoogleDocument(url) || BridgeConfig.isGoogleAccount(url) {
            reveal(url)
        }
    }

    func reveal(_ url: URL?) {
        guard !ready else { return }
        if let url { print("page ready \(url.absoluteString)") }
        ready = true
    }

    func showWorkerPage(_ url: URL?) {
        guard !ready, BridgeConfig.isWorkerGate(url) else { return }
        ready = true
    }

    func coverWhileReloading() {
        ready = false
        pageLoaded = false
    }

    func openNativeShell() {
        openShell = true
    }

    func navigationFinished(_ url: URL?) {
        updateLocation(url)
        guard !BridgeConfig.isGoogleDocument(url),
              let url,
              !BridgeConfig.isWorkerGate(url),
              !BridgeConfig.isGoogleAccount(url) else { return }
        UserDefaults.standard.set(true, forKey: BridgeConfig.useAppH5Key)
    }

    func receive(_ body: Any) {
        guard let envelope = body as? [String: Any] else {
            print("bridge payload is not an object")
            return
        }
        let handler = envelope["handlerName"] as? String ?? ""
        print("bridge handler \(handler)")
        guard let args = envelope["args"] as? [Any],
              let event = args.first as? [String: Any],
              let type = event["type"] as? String else {
            print("bridge event missing type")
            return
        }
        print("bridge type \(type)")
        let data = event["data"]
        switch type {
        case "web:ready":
            print("webReady")
            emitter.markReady()
        case "user:logout":
            print("userLogout")
        case "user:recharge":
            // v1: in-app purchase returns in the next version.
            // recharge(data)
            emitter.emit(type: "flutter:rechargeRes", data: ["data": "{\"status\":4,\"desc\":\"Purchases are not available in this version\",\"transactionId\":null,\"transactionsId\":null,\"payOrderId\":null,\"token\":null,\"productId\":null,\"sign\":null}"])
        case "user:loginByApple":
            apple.start(emitter: emitter)
        case "user:getAdjustInfo":
            AdjustBridge.shared.emitter = emitter
            AdjustBridge.shared.respond()
        case "user:rechargePaySpeedworld":
            ExternalBrowser.openPayment(data)
        case "user:openSystemBrowser":
            ExternalBrowser.openPage(data)
        case "user:getPushToken":
            pushTask?.cancel()
            pushTask = Task { [emitter] in
                let payload = await PushBridge.tokenPayload()
                if Task.isCancelled { return }
                emitter.emit(type: "flutter:getPushTokenRes", data: ["data": payload])
            }
        default:
            print("unhandled bridge type \(type)")
        }
    }

    // v1: App Store purchases return in the next version.
    // private func recharge(_ data: Any?) {
    //     guard let fields = data as? [String: Any],
    //           let no = fields["no"] as? String,
    //           let order = fields["payOrderId"] as? String else {
    //         PurchaseBridge.shared.buy(no: "", payOrderId: "")
    //         return
    //     }
    //     PurchaseBridge.shared.buy(no: no, payOrderId: order)
    // }
}

struct H5Container: View {
    @EnvironmentObject private var gate: LaunchGate
    @StateObject private var bridge = H5BridgeModel()

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                H5WebView(bridge: bridge)
                if !bridge.ready {
                    LaunchCover()
                }
            }
            if bridge.showsContinue {
                PrimaryButton(title: "Continue") {
                    gate.enterApp()
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .background(Theme.background)
            }
        }
        .background(Color.white)
        .onChange(of: bridge.openShell) { _, open in
            if open { gate.showShell() }
        }
    }
}

private enum WebKitJIT {
    static func disableIfPossible(_ preferences: WKPreferences) {
        UserDefaults.standard.set(false, forKey: "WebKitJSCJITEnabledDefaultsKey")
        UserDefaults.standard.set(false, forKey: "WebKitJSCFTLJITEnabledDefaultsKey")
        let names = ["setJITEnabled:", "_setJavaScriptJITEnabled:", "setJavaScriptJITEnabled:"]
        for name in names {
            let selector = NSSelectorFromString(name)
            guard preferences.responds(to: selector),
                  let method = class_getInstanceMethod(type(of: preferences), selector) else { continue }
            typealias SetBool = @convention(c) (AnyObject, Selector, Bool) -> Void
            let implementation = unsafeBitCast(method_getImplementation(method), to: SetBool.self)
            implementation(preferences, selector, false)
            print("javascript jit disabled via \(name)")
            return
        }
        print("javascript jit preference is unavailable")
    }
}

private struct H5WebView: UIViewRepresentable {
    var bridge: H5BridgeModel

    func makeCoordinator() -> Coordinator {
        Coordinator(bridge: bridge)
    }

    func makeUIView(context: Context) -> WKWebView {
        let content = WKUserContentController()
        content.add(context.coordinator, name: "NaviveAppHandle")
        content.add(context.coordinator, name: "AppAgentLog")
        let configuration = WKWebViewConfiguration()
        configuration.userContentController = content
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
        WebKitJIT.disableIfPossible(configuration.preferences)
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.isOpaque = true
        webView.backgroundColor = .white
        webView.scrollView.backgroundColor = .white
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        if #available(iOS 16.4, *) {
            webView.isInspectable = true
        }
        AdjustBridge.shared.emitter = bridge.emitter
        bridge.attach(webView)
        context.coordinator.start(webView)
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.stop()
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "NaviveAppHandle")
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "AppAgentLog")
    }

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
        let bridge: H5BridgeModel
        private let launchURL = BridgeConfig.launchURL
        private let monitor = NWPathMonitor()
        private var webView: WKWebView?
        private var current: WKNavigation?
        private var loaded = false
        private var retries = 0
        private var retryTask: DispatchWorkItem?
        private var agent = ""
        private var networkReady = false
        private var startup: Task<Void, Never>?
        private var workerReveal: DispatchWorkItem?
        private var readyFallback: DispatchWorkItem?
        private var terminateReload: DispatchWorkItem?
        private var terminateReloads = 0

        init(bridge: H5BridgeModel) {
            self.bridge = bridge
            super.init()
        }

        func start(_ webView: WKWebView) {
            self.webView = webView
            monitor.pathUpdateHandler = { [weak self] path in
                DispatchQueue.main.async {
                    self?.networkChanged(path.status == .satisfied)
                }
            }
            monitor.start(queue: DispatchQueue(label: "h5.network"))
            NotificationCenter.default.addObserver(self, selector: #selector(becameActive), name: UIApplication.didBecomeActiveNotification, object: nil)
            let url = launchURL
            startup = Task { [weak self] in
                let allowed = await Self.confirmNetwork(url)
                guard allowed else {
                    await MainActor.run {
                        guard let self, !Task.isCancelled else { return }
                        print("network permission was not granted within 15s")
                        self.bridge.openNativeShell()
                    }
                    return
                }
                let adid = await AdjustBridge.shared.adid(wait: 45)
                await MainActor.run {
                    guard let self, !Task.isCancelled else { return }
                    self.networkReady = true
                    self.agent = BridgeConfig.appAgent(adjustAdId: adid)
                    if adid.isEmpty {
                        print("opening page without adjust adid")
                    } else {
                        print("opening page with adjust adid \(adid)")
                    }
                    self.installAgentScript()
                    self.load()
                    AdjustBridge.shared.whenAdid { [weak self] adid in
                        self?.updateAgent(adid)
                    }
                }
            }
        }

        func stop() {
            startup?.cancel()
            retryTask?.cancel()
            workerReveal?.cancel()
            readyFallback?.cancel()
            terminateReload?.cancel()
            monitor.cancel()
            NotificationCenter.default.removeObserver(self)
            webView = nil
        }

        private static func confirmNetwork(_ url: URL) async -> Bool {
            let deadline = Date().addingTimeInterval(15)
            while Date() < deadline {
                if Task.isCancelled { return false }
                if await probe(url) { return true }
                let remaining = deadline.timeIntervalSinceNow
                if remaining <= 0 { break }
                try? await Task.sleep(nanoseconds: UInt64(min(1, remaining) * 1_000_000_000))
            }
            return false
        }

        private static func probe(_ url: URL) async -> Bool {
            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 5)
            request.httpMethod = "GET"
            do {
                let (_, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse else { return true }
                let ok = (200..<400).contains(http.statusCode)
                if ok { print("network probe succeeded") }
                return ok
            } catch {
                print("network probe failed: \((error as NSError).code) \(error.localizedDescription)")
                return false
            }
        }

        @objc private func becameActive() {
            guard !loaded, current == nil else { return }
            load()
        }

        private func networkChanged(_ available: Bool) {
            guard available, !loaded, current == nil else { return }
            load()
        }

        private func installAgentScript() {
            guard let webView, !agent.isEmpty else { return }
            let controller = webView.configuration.userContentController
            controller.removeAllUserScripts()
            controller.addUserScript(WKUserScript(source: H5BridgeScript.install(appAgent: agent), injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }

        private func updateAgent(_ adid: String) {
            let updated = BridgeConfig.appAgent(adjustAdId: adid)
            guard updated != agent else { return }
            agent = updated
            let literal = (try? JSONEncoder().encode(updated)).flatMap { String(data: $0, encoding: .utf8) } ?? "\"\""
            print("adjust adid applied \(adid)")
            webView?.evaluateJavaScript("window.__APP_AGENT__ = \(literal);", completionHandler: nil)
        }

        private func load() {
            guard networkReady, !bridge.openShell, !loaded, !agent.isEmpty, let webView else { return }
            retryTask?.cancel()
            var request = URLRequest(url: launchURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
            request.setValue(agent, forHTTPHeaderField: "App-Agent")
            print("page load \(launchURL.absoluteString)\nApp-Agent: \(agent)")
            current = webView.load(request)
        }

        private func failed(_ navigation: WKNavigation?, error: Error) {
            guard navigation == nil || navigation === current else { return }
            current = nil
            guard !loaded else { return }
            print("h5 load failed: \(error.localizedDescription)")
            retries += 1
            guard retries <= 6 else { return }
            let delay = min(0.6 * pow(2, Double(min(retries - 1, 4))), 8)
            let work = DispatchWorkItem { [weak self] in
                self?.load()
            }
            retryTask = work
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.name == "AppAgentLog" {
                print("web request\n\(message.body)")
                return
            }
            bridge.receive(message.body)
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            let mainFrame = navigationAction.targetFrame?.isMainFrame != false
            if mainFrame {
                bridge.updateLocation(navigationAction.request.url)
            }
            if mainFrame, let url = navigationAction.request.url {
                print("page redirect \(url.absoluteString)")
            }
            decisionHandler(.allow)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            print("web content process terminated")
            current = nil
            loaded = false
            bridge.coverWhileReloading()
            terminateReloads += 1
            guard terminateReloads <= 2 else {
                print("web content reload stopped")
                return
            }
            terminateReload?.cancel()
            let work = DispatchWorkItem { [weak self, weak webView] in
                guard let self, let webView else { return }
                guard let url = webView.url else {
                    self.load()
                    return
                }
                webView.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20))
            }
            terminateReload = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: work)
        }

        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            let url = navigationAction.request.url?.absoluteString ?? ""
            print("page window \(url)")
            if navigationAction.targetFrame == nil {
                webView.load(navigationAction.request)
            }
            return nil
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            current = navigation
            bridge.updateLocation(webView.url)
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            bridge.updateLocation(webView.url)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard navigation === current || current == nil else { return }
            current = nil
            loaded = true
            retries = 0
            retryTask?.cancel()
            monitor.cancel()
            bridge.markDocumentFinished(webView.url)
            bridge.navigationFinished(webView.url)
            if BridgeConfig.isWorkerGate(webView.url) {
                workerReveal?.cancel()
                let work = DispatchWorkItem { [weak self] in
                    guard let self else { return }
                    self.bridge.showWorkerPage(self.webView?.url)
                }
                workerReveal = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 8, execute: work)
            } else if !BridgeConfig.isGoogleDocument(webView.url), !BridgeConfig.isGoogleAccount(webView.url) {
                readyFallback?.cancel()
                let work = DispatchWorkItem { [weak self] in
                    guard let self, !self.bridge.ready else { return }
                    print("page ready fallback")
                    self.bridge.reveal(self.webView?.url)
                }
                readyFallback = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 25, execute: work)
            }
            webView.evaluateJavaScript(H5BridgeScript.install(appAgent: agent), completionHandler: nil)
            webView.evaluateJavaScript("window.dispatchEvent(new Event('resize'))", completionHandler: nil)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            failed(navigation, error: error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            failed(navigation, error: error)
        }
    }
}
