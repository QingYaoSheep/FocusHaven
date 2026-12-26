import SwiftUI
import WebKit
import UIKit

/// The user chooses a public, non-musical rain video; Bilibili supplies the official player.
/// No downloading, removing controls, scraping stream addresses, or persistent login.
struct BilibiliVideoPanel: View {
    let reference: BilibiliVideoReference
    var active: Bool
    @State private var status: PlayerStatus = .loading
    @State private var reload = UUID()
    @AppStorage("appearance.economyRendering") private var economy = false
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var thermalState = ProcessInfo.processInfo.thermalState
    private var canLoad:Bool {
        BackgroundRenderBudget.videoAllowed(active:active,reduceMotion:false,economy:economy,lowPower:lowPower,
            thermalPressure:thermalState == .serious || thermalState == .critical)
    }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    enum PlayerStatus: Equatable { case loading, ready, failed }

    var body: some View {
        VStack(spacing: 7) {
            ZStack {
                RoundedRectangle(cornerRadius: 14).fill(.black.opacity(0.64))
                if canLoad {
                    BilibiliWebPlayer(reference: reference, autoplay: !reduceMotion, status: $status, reload: reload)
                        .id(reduceMotion)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    if status == .loading {
                        VStack(spacing: 7) {
                            ProgressView()
                            Text("正在连接 B 站播放器").font(.caption)
                        }.padding(12).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                            .allowsHitTesting(false)
                    }
                    if status == .failed {
                        VStack(spacing: 8) {
                            Image(systemName: "wifi.slash").font(.title3)
                            Text("播放器无法连接").font(.subheadline.weight(.medium))
                            Button("重新加载") { status = .loading; reload = UUID() }.buttonStyle(.glass)
                        }.padding(16).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 15))
                    }
                } else {
                    VStack(spacing: 5) {
                        Image(systemName: "play.rectangle").font(.title2)
                        Text(active ? "节能或设备发热时暂停联网视频":"离开页面时停止加载视频").font(.caption)
                    }.foregroundStyle(.secondary)
                }
            }.aspectRatio(16/9, contentMode: .fit)
            HStack(spacing: 9) {
                Label("B 站官方播放器 · 默认静音", systemImage: "play.rectangle")
                    .font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                Spacer()
                Button { openURL(reference.webURL) } label: {
                    Label("原视频", systemImage: "arrow.up.right")
                        .font(.caption.weight(.medium))
                }.buttonStyle(.plain)
            }
        }
        .onChange(of: canLoad) { _, now in if now { status = .loading; reload = UUID() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSProcessInfoPowerStateDidChange)) { _ in
            lowPower=ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .onReceive(NotificationCenter.default.publisher(for:ProcessInfo.thermalStateDidChangeNotification)) { _ in
            thermalState=ProcessInfo.processInfo.thermalState
        }
    }
}

private struct BilibiliWebPlayer: UIViewRepresentable {
    let reference: BilibiliVideoReference
    var autoplay: Bool
    @Binding var status: BilibiliVideoPanel.PlayerStatus
    var reload: UUID

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var parent: BilibiliWebPlayer
        var currentURL: URL?
        var token: UUID?
        var timeout: Task<Void,Never>?
        init(parent: BilibiliWebPlayer) { self.parent = parent }
        func update(_ status: BilibiliVideoPanel.PlayerStatus) {
            timeout?.cancel(); timeout = nil
            Task { @MainActor [weak self] in self?.parent.status = status }
        }
        func watchTimeout() {
            timeout?.cancel()
            timeout = Task { @MainActor [weak self] in
                try? await Task.sleep(for:.seconds(16))
                guard !Task.isCancelled, let self, self.parent.status == .loading else { return }
                self.parent.status = .failed
            }
        }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { update(.ready) }
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { update(.failed) }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            if (error as NSError).code != NSURLErrorCancelled { update(.failed) }
        }
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { update(.failed) }
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy)->Void) {
            guard let url = action.request.url else { decisionHandler(.cancel); return }
            if action.targetFrame?.isMainFrame == false { decisionHandler(.allow); return }
            if url.scheme == "https", url.host == BilibiliVideoReference.playerHost {
                decisionHandler(.allow)
            } else {
                if action.navigationType == .linkActivated, url.scheme == "https",
                   let host = url.host, BilibiliVideoReference.webpageHosts.contains(host) {
                    UIApplication.shared.open(url)
                }
                decisionHandler(.cancel)
            }
        }
        func webView(_ webView: WKWebView, createWebViewWith config: WKWebViewConfiguration,
                     for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url=action.request.url, url.scheme=="https", let host=url.host,
               BilibiliVideoReference.webpageHosts.contains(host) {
                UIApplication.shared.open(url)
            }
            return nil
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(parent:self) }
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = autoplay ? [] : .all
        config.websiteDataStore = .nonPersistent()
        let view = WKWebView(frame:.zero,configuration:config)
        view.isOpaque = false
        view.backgroundColor = .black
        view.scrollView.isScrollEnabled = false
        view.navigationDelegate = context.coordinator
        view.uiDelegate = context.coordinator
        return view
    }
    func updateUIView(_ view: WKWebView, context: Context) {
        context.coordinator.parent = self
        let url = reference.playerURL(autoplay:autoplay)
        if context.coordinator.currentURL != url || context.coordinator.token != reload {
            context.coordinator.currentURL = url
            context.coordinator.token = reload
            view.stopLoading()
            view.load(URLRequest(url:url))
            context.coordinator.watchTimeout()
        }
    }
    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.timeout?.cancel()
        uiView.stopLoading()
        uiView.navigationDelegate = nil
        uiView.uiDelegate = nil
        // Remove the page, so no hidden stream is playing after dismissal.
        uiView.loadHTMLString("",baseURL:nil)
    }
}

struct BilibiliVideoPicker: View {
    var existing: String
    let ownerAuthorized:Bool
    let apply: (BilibiliVideoReference)->Bool
    @State private var input = ""
    @State private var error: String?
    @State private var activeResolution:BilibiliResolutionIntent?
    @State private var resolveTask:Task<Void,Never>?
    @State private var presented=false
    private var resolving:Bool {activeResolution != nil}
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            Form {
                Section("选择雨声视频") {
                    Button {
                        var c = URLComponents(string:"https://search.bilibili.com/all")!
                        c.queryItems=[.init(name:"keyword",value:"雨声 雨林 助眠 无音乐")]
                        if let url=c.url { openURL(url) }
                    } label: { Label("去 B 站搜索无音乐雨声视频",systemImage:"magnifyingglass") }
                    TextField("粘贴 BV 号、视频链接或 b23.tv 分享链接",text:$input,axis:.vertical)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().lineLimit(2...4)
                    if let error { Text(error).font(.caption).foregroundStyle(.red) }
                    if !ownerAuthorized && error==nil {
                        Text("当前雨景或视频选择已变化，请重新打开后选择。").font(.caption).foregroundStyle(.secondary)
                    }
                    if resolving { ProgressView("正在检查分享链接") }
                }
                Section("播放方式") {
                    Text("视频由 B 站官方外链播放器联网加载。请选择允许站外播放的无音乐自然雨声视频；默认静音，系统允许时自动播放；减弱动态效果下需手动播放，环境声继续使用本应用。播放、暂停、清晰度、广告与限制由 B 站负责，不下载视频，不绕过会员、地区或版权限制。").font(.caption).foregroundStyle(.secondary)
                    Link("B 站外链播放器使用说明",destination:URL(string:"https://player.bilibili.com/")!)
                }
            }.navigationTitle("B 站雨声视频")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.cancellationAction) {
                        Button("取消") {invalidateResolution();dismiss()}
                    }
                    ToolbarItem(placement:.confirmationAction) {
                        Button("应用") {resolveSelection()}
                            .disabled(!ownerAuthorized || resolving || input.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                    }
                }
                .onAppear {
                    presented=true
                    if input.isEmpty {input=existing}
                }
                .onChange(of:input) {_,value in
                    if let activeResolution,activeResolution.input != value {invalidateResolution()}
                }
                .onChange(of:ownerAuthorized) {_,allowed in
                    if !allowed && resolving {
                        invalidateResolution()
                        error="当前操作已变化，未应用此链接。请重新选择或打开。"
                    }
                }
                .onDisappear {
                    presented=false
                    invalidateResolution()
                }
        }
        // Cancel remains immediately available while a link is being checked.
        // Avoid an interactive dismissal transition racing a late reply.
        .interactiveDismissDisabled(resolving)
    }
    private func invalidateResolution() {
        activeResolution=nil
        resolveTask?.cancel()
        resolveTask=nil
    }
    private func resolveSelection() {
        guard presented,ownerAuthorized,!resolving,!input.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else {return}
        let request=BilibiliResolutionIntent(input:input)
        activeResolution=request
        error=nil
        resolveTask=Task { @MainActor in
            let chosen=await ShortBilibiliLink.resolve(request.input)
            guard request.permits(active:activeResolution,currentInput:input,presented:presented,
                                  cancelled:Task.isCancelled) else {return}
            guard ownerAuthorized else {
                invalidateResolution()
                error="当前雨景或视频选择已变化，未应用此链接。"
                return
            }
            activeResolution=nil
            resolveTask=nil
            if let chosen {
                if apply(chosen) {dismiss()}
                else {error="当前雨景或视频选择已变化，未应用此链接。请重新打开后选择。"}
            } else {error="无法识别链接。请检查分享地址，或粘贴完整的 BV 视频链接。"}
        }
    }
}

/// Resolve only a user-entered HTTPS b23.tv link, without opening the final video page or other hosts.
private enum ShortBilibiliLink {
    final class RedirectStopper: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?)->Void) { completionHandler(nil) }
    }
    static func resolve(_ text: String) async -> BilibiliVideoReference? {
        guard !Task.isCancelled else {return nil}
        if let direct=BilibiliVideoReference(text) { return direct }
        guard text.count<=2048,
            let range=text.range(of:#"https://b23\.tv/[A-Za-z0-9]+"#,options:.regularExpression),
            var url=URL(string:String(text[range])) else { return nil }
        let config=URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest=8; config.timeoutIntervalForResource=12
        let session=URLSession(configuration:config,delegate:RedirectStopper(),delegateQueue:nil)
        defer { session.invalidateAndCancel() }
        for _ in 0..<3 {
            guard !Task.isCancelled,url.scheme=="https",url.host=="b23.tv",url.user==nil,url.password==nil,url.port==nil else {return nil}
            var request=URLRequest(url:url); request.httpMethod="HEAD"
            guard let (_,response)=try? await session.data(for:request),!Task.isCancelled,
                  let http=response as? HTTPURLResponse,
                  (300..<400).contains(http.statusCode), let location=http.value(forHTTPHeaderField:"Location"),
                  let target=URL(string:location,relativeTo:url)?.absoluteURL else { return nil }
            if let final=BilibiliVideoReference(target.absoluteString) { return final }
            url=target
        }
        return nil
    }
}
