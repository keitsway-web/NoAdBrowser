import SwiftUI
import WebKit

public struct BrowserWebView: UIViewRepresentable {
    @Binding public var url: URL?
    @Binding public var title: String
    @Binding public var isLoading: Bool
    @Binding public var canGoBack: Bool
    @Binding public var canGoForward: Bool
    @Binding public var blockedCount: Int
    public var isAdBlockEnabled: Bool

    public var onVideoDetected: (DetectedVideo) -> Void
    public var onWebViewCreated: ((WKWebView) -> Void)?

    public func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    public func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []

        ScriptInjector.shared.injectScripts(into: configuration.userContentController, isAdBlockEnabled: isAdBlockEnabled)

        configuration.userContentController.add(context.coordinator, name: "videoDetected")
        configuration.userContentController.add(context.coordinator, name: "popupBlocked")

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true

        // Enable Pinch-to-Zoom (Pinch in / out)
        webView.scrollView.minimumZoomScale = 1.0
        webView.scrollView.maximumZoomScale = 5.0
        webView.scrollView.bounces = true

        context.coordinator.webView = webView
        onWebViewCreated?(webView)

        if let targetURL = url {
            webView.load(URLRequest(url: targetURL))
        }

        return webView
    }

    public func updateUIView(_ uiView: WKWebView, context: Context) {
        if context.coordinator.previousAdBlockState != isAdBlockEnabled {
            context.coordinator.previousAdBlockState = isAdBlockEnabled
            ScriptInjector.shared.injectScripts(into: uiView.configuration.userContentController, isAdBlockEnabled: isAdBlockEnabled)
        }

        if let targetURL = url, uiView.url != targetURL, !isLoading {
            uiView.load(URLRequest(url: targetURL))
        }
    }

    // MARK: - Coordinator
    public class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        var parent: BrowserWebView
        weak var webView: WKWebView?
        var previousAdBlockState: Bool

        init(_ parent: BrowserWebView) {
            self.parent = parent
            self.previousAdBlockState = parent.isAdBlockEnabled
        }

        public func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.name == "videoDetected", let dict = message.body as? [String: Any] {
                guard let urlString = dict["url"] as? String, let videoURL = URL(string: urlString) else { return }
                let typeString = dict["type"] as? String ?? "mp4"
                let title = dict["title"] as? String ?? "Video"
                let videoType: VideoType = (typeString == "m3u8" || urlString.contains(".m3u8")) ? .m3u8 : .mp4

                let detected = DetectedVideo(
                    pageTitle: title,
                    originalURL: videoURL,
                    type: videoType
                )

                if videoType == .m3u8 {
                    HLSParser.shared.parseMasterPlaylist(url: videoURL) { result in
                        var videoWithResolutions = detected
                        switch result {
                        case .success(let resolutions):
                            videoWithResolutions.availableResolutions = resolutions
                        case .failure:
                            let defaultRes = VideoResolution(resolutionName: "Standard Quality", width: 0, height: 0, bandwidth: 0, playlistURL: videoURL)
                            videoWithResolutions.availableResolutions = [defaultRes]
                        }
                        DispatchQueue.main.async {
                            self.parent.onVideoDetected(videoWithResolutions)
                        }
                    }
                } else {
                    var videoWithResolutions = detected
                    let directRes = VideoResolution(resolutionName: "MP4 Direct Stream", width: 0, height: 0, bandwidth: 0, playlistURL: videoURL)
                    videoWithResolutions.availableResolutions = [directRes]
                    DispatchQueue.main.async {
                        self.parent.onVideoDetected(videoWithResolutions)
                    }
                }
            } else if message.name == "popupBlocked" {
                DispatchQueue.main.async {
                    self.parent.blockedCount += 1
                }
            }
        }

        public func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if navigationAction.targetFrame == nil {
                if parent.isAdBlockEnabled && navigationAction.navigationType == .linkActivated {
                    webView.load(navigationAction.request)
                }
                DispatchQueue.main.async {
                    self.parent.blockedCount += 1
                }
                decisionHandler(.cancel)
                return
            }

            parent.url = navigationAction.request.url
            decisionHandler(.allow)
        }

        public func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.parent.isLoading = true
            }
        }

        public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.parent.isLoading = false
                self.parent.title = webView.title ?? "Web Page"
                self.parent.canGoBack = webView.canGoBack
                self.parent.canGoForward = webView.canGoForward
            }
        }

        public func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async {
                self.parent.isLoading = false
            }
        }

        public func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if parent.isAdBlockEnabled {
                DispatchQueue.main.async {
                    self.parent.blockedCount += 1
                }
                return nil
            }
            return nil
        }
    }
}
