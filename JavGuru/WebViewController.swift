import UIKit
import WebKit

final class WebViewController: UIViewController {

    // MARK: - 属性

    private var webView: WKWebView?
    private let progressBar = UIProgressView(progressViewStyle: .bar)
    private let refreshControl = UIRefreshControl()
    private var observers: [NSKeyValueObservation] = []

    private var backButton: UIBarButtonItem?
    private var forwardButton: UIBarButtonItem?

    private var adBlockRuleList: WKContentRuleList?
    private var didSetupWebView = false
    private var setupFallback: DispatchWorkItem?
    private var downloadDestinations: [ObjectIdentifier: URL] = [:]

    private let accentColor = UIColor(red: 1.0, green: 0.23, blue: 0.36, alpha: 1.0)
    private let barColor = UIColor(red: 0.07, green: 0.08, blue: 0.11, alpha: 1.0)

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = barColor
        configureNavigationBar()
        configureToolbar()
        configureProgressBar()
        bootstrap()
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { return .lightContent }

    deinit {
        observers.forEach { $0.invalidate() }
    }

    // MARK: - 启动流程

    /// 先把广告拦截规则准备好，再创建 WebView，保证第一个页面就干净。
    private func bootstrap() {
        let fallback = DispatchWorkItem { [weak self] in
            self?.setupWebView()
        }
        setupFallback = fallback
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0, execute: fallback)

        AdBlocker.shared.prepare { [weak self] list in
            guard let self = self else { return }
            self.adBlockRuleList = list
            self.setupFallback?.cancel()
            self.setupWebView()
        }
    }

    private func makeConfiguration() -> WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = WKWebsiteDataStore.default()
        configuration.allowsInlineMediaPlayback = true
        configuration.allowsAirPlayForMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.applicationNameForUserAgent = "JavGuru/" + AppConfig.appVersion

        if Settings.shared.popupGuardEnabled {
            let script = WKUserScript(source: UserScripts.popupGuard,
                                      injectionTime: .atDocumentStart,
                                      forMainFrameOnly: false)
            configuration.userContentController.addUserScript(script)
        }
        if Settings.shared.adBlockEnabled, let rules = adBlockRuleList {
            configuration.userContentController.add(rules)
        }
        return configuration
    }

    private func setupWebView() {
        guard !didSetupWebView else { return }
        didSetupWebView = true

        let webView = WKWebView(frame: .zero, configuration: makeConfiguration())
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.customUserAgent = Settings.shared.customUserAgent
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic
        webView.scrollView.refreshControl = refreshControl
        webView.isOpaque = false
        webView.backgroundColor = .clear

        view.insertSubview(webView, belowSubview: progressBar)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        self.webView = webView
        observeWebView(webView)

        refreshControl.addTarget(self, action: #selector(handlePullToRefresh), for: .valueChanged)

        load(Settings.shared.startURL)
    }

    // MARK: - 界面搭建

    private func configureNavigationBar() {
        navigationItem.rightBarButtonItem = UIBarButtonItem(image: UIImage(systemName: "ellipsis.circle"),
                                                            style: .plain,
                                                            target: self,
                                                            action: #selector(showMenu))
        navigationItem.backButtonTitle = "返回"

        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = barColor
        appearance.titleTextAttributes = [.foregroundColor: UIColor.white]
        appearance.shadowColor = .clear

        navigationController?.navigationBar.standardAppearance = appearance
        navigationController?.navigationBar.scrollEdgeAppearance = appearance
        navigationController?.navigationBar.compactAppearance = appearance
        navigationController?.navigationBar.tintColor = accentColor
    }

    private func configureToolbar() {
        let back = UIBarButtonItem(image: UIImage(systemName: "chevron.left"), style: .plain,
                                   target: self, action: #selector(goBack))
        let forward = UIBarButtonItem(image: UIImage(systemName: "chevron.right"), style: .plain,
                                      target: self, action: #selector(goForward))
        let home = UIBarButtonItem(image: UIImage(systemName: "house"), style: .plain,
                                   target: self, action: #selector(goHome))
        let reload = UIBarButtonItem(image: UIImage(systemName: "arrow.clockwise"), style: .plain,
                                     target: self, action: #selector(reloadPage))
        let safari = UIBarButtonItem(image: UIImage(systemName: "safari"), style: .plain,
                                     target: self, action: #selector(openInSafari))

        back.isEnabled = false
        forward.isEnabled = false
        backButton = back
        forwardButton = forward

        func spacer() -> UIBarButtonItem {
            return UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
        }

        toolbarItems = [back, spacer(), forward, spacer(), home, spacer(), reload, spacer(), safari]

        let appearance = UIToolbarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = barColor
        navigationController?.toolbar.standardAppearance = appearance
        navigationController?.toolbar.scrollEdgeAppearance = appearance
        navigationController?.toolbar.tintColor = accentColor
        navigationController?.setToolbarHidden(false, animated: false)
    }

    private func configureProgressBar() {
        progressBar.translatesAutoresizingMaskIntoConstraints = false
        progressBar.trackTintColor = .clear
        progressBar.tintColor = accentColor
        progressBar.progress = 0
        view.addSubview(progressBar)

        NSLayoutConstraint.activate([
            progressBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            progressBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            progressBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            progressBar.heightAnchor.constraint(equalToConstant: 2.5)
        ])
    }

    private func observeWebView(_ webView: WKWebView) {
        observers.append(webView.observe(\.estimatedProgress, options: [.new]) { [weak self] webView, _ in
            let progress = Float(webView.estimatedProgress)
            self?.progressBar.setProgress(progress, animated: true)
            self?.progressBar.isHidden = progress >= 1.0
        })

        observers.append(webView.observe(\.title, options: [.new]) { [weak self] webView, _ in
            let title = webView.title ?? ""
            self?.navigationItem.title = title.isEmpty ? "JavGuru" : title
        })

        observers.append(webView.observe(\.url, options: [.new]) { [weak self] webView, _ in
            guard let self = self, let url = webView.url else { return }
            let scheme = url.scheme?.lowercased() ?? ""
            if scheme == "http" || scheme == "https" {
                Settings.shared.lastURL = url
            }
            self.updateBarButtons()
        })

        observers.append(webView.observe(\.canGoBack, options: [.new]) { [weak self] _, _ in
            self?.updateBarButtons()
        })

        observers.append(webView.observe(\.canGoForward, options: [.new]) { [weak self] _, _ in
            self?.updateBarButtons()
        })
    }

    private func updateBarButtons() {
        backButton?.isEnabled = webView?.canGoBack ?? false
        forwardButton?.isEnabled = webView?.canGoForward ?? false
    }

    // MARK: - 基础操作

    private func load(_ url: URL) {
        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        request.cachePolicy = .useProtocolCachePolicy
        webView?.load(request)
    }

    @objc private func goBack() { webView?.goBack() }
    @objc private func goForward() { webView?.goForward() }
    @objc private func goHome() { load(AppConfig.homeURL) }
    @objc private func handlePullToRefresh() { webView?.reload() }

    @objc private func reloadPage() {
        if webView?.url == nil {
            load(Settings.shared.startURL)
        } else {
            webView?.reload()
        }
    }

    @objc private func openInSafari() {
        guard let url = webView?.url else { return }
        UIApplication.shared.open(url, options: [:], completionHandler: nil)
    }

    // MARK: - 菜单

    @objc private func showMenu() {
        let sheet = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)

        let uaTitle = Settings.shared.desktopUAEnabled ? "切换到手机版页面" : "切换到电脑版页面"
        sheet.addAction(UIAlertAction(title: uaTitle, style: .default) { [weak self] _ in
            Settings.shared.desktopUAEnabled.toggle()
            self?.applySettingsChange()
        })

        let adTitle = Settings.shared.adBlockEnabled ? "关闭广告拦截" : "开启广告拦截"
        sheet.addAction(UIAlertAction(title: adTitle, style: .default) { [weak self] _ in
            Settings.shared.adBlockEnabled.toggle()
            self?.applySettingsChange()
        })

        let popupTitle = Settings.shared.popupGuardEnabled ? "关闭弹窗拦截" : "开启弹窗拦截"
        sheet.addAction(UIAlertAction(title: popupTitle, style: .default) { [weak self] _ in
            Settings.shared.popupGuardEnabled.toggle()
            self?.applySettingsChange()
        })

        let lockTitle = Settings.shared.lockEnabled ? "关闭应用锁" : "开启应用锁（面容 / 密码）"
        sheet.addAction(UIAlertAction(title: lockTitle, style: .default) { _ in
            Settings.shared.lockEnabled.toggle()
        })

        sheet.addAction(UIAlertAction(title: "在 Safari 中打开", style: .default) { [weak self] _ in
            self?.openInSafari()
        })

        sheet.addAction(UIAlertAction(title: "复制当前链接", style: .default) { [weak self] _ in
            guard let url = self?.webView?.url else { return }
            UIPasteboard.general.string = url.absoluteString
        })

        sheet.addAction(UIAlertAction(title: "清除缓存与 Cookie", style: .destructive) { [weak self] _ in
            self?.clearBrowsingData()
        })

        sheet.addAction(UIAlertAction(title: "关于", style: .default) { [weak self] _ in
            self?.showAbout()
        })

        sheet.addAction(UIAlertAction(title: "取消", style: .cancel, handler: nil))

        if let popover = sheet.popoverPresentationController {
            popover.barButtonItem = navigationItem.rightBarButtonItem
        }
        present(sheet, animated: true, completion: nil)
    }

    /// 开关变化后重建注入内容并刷新。
    private func applySettingsChange() {
        guard let webView = webView else { return }
        let controller = webView.configuration.userContentController
        controller.removeAllUserScripts()
        controller.removeAllContentRuleLists()

        if Settings.shared.popupGuardEnabled {
            let script = WKUserScript(source: UserScripts.popupGuard,
                                      injectionTime: .atDocumentStart,
                                      forMainFrameOnly: false)
            controller.addUserScript(script)
        }
        if Settings.shared.adBlockEnabled, let rules = adBlockRuleList {
            controller.add(rules)
        }
        webView.customUserAgent = Settings.shared.customUserAgent
        webView.reload()
    }

    private func clearBrowsingData() {
        let dataTypes = WKWebsiteDataStore.allWebsiteDataTypes()
        WKWebsiteDataStore.default().removeData(ofTypes: dataTypes, modifiedSince: .distantPast) { [weak self] in
            URLCache.shared.removeAllCachedResponses()
            DispatchQueue.main.async {
                Settings.shared.lastURL = nil
                self?.load(AppConfig.homeURL)
            }
        }
    }

    private func showAbout() {
        let message = "JavGuru " + AppConfig.appVersion + " (Build " + AppConfig.buildNumber + ")\n\n"
            + "这是一个把网页封装成 App 的浏览器外壳：\n"
            + "· 内置广告拦截与弹窗拦截\n"
            + "· 支持全屏播放、下载、下拉刷新\n"
            + "· 可开启面容/密码应用锁\n\n"
            + "站点地址：" + AppConfig.homeURLString
        let alert = UIAlertController(title: "关于", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "好", style: .default, handler: nil))
        presentFromTop(alert)
    }

    // MARK: - 错误页

    private func showLoadError(_ error: Error, url: URL?) {
        guard let webView = webView else { return }
        let target = (url ?? AppConfig.homeURL).absoluteString
        let html = """
        <!doctype html>
        <html>
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>
            body { background:#0b0d12; color:#e8eaf0; font-family:-apple-system,BlinkMacSystemFont,sans-serif;
                   margin:0; padding:90px 28px; text-align:center; }
            h2 { font-size:20px; margin:0 0 12px 0; }
            p { color:#8b93a7; font-size:14px; line-height:1.7; margin:0 0 8px 0; }
            .hint { color:#5c6377; font-size:12px; word-break:break-all; }
            a.btn { display:inline-block; margin-top:26px; padding:13px 30px; border-radius:999px;
                    background:#ff3b5c; color:#ffffff; text-decoration:none; font-weight:600; font-size:15px; }
        </style>
        </head>
        <body>
            <h2>页面加载失败</h2>
            <p>请检查网络连接后重试。<br>如果一直失败，可能是当前网络无法访问该站点。</p>
            <p class="hint">\(htmlEscape(error.localizedDescription))</p>
            <a class="btn" href="\(htmlEscape(target))">重新加载</a>
        </body>
        </html>
        """
        webView.loadHTMLString(html, baseURL: nil)
    }

    private func htmlEscape(_ text: String) -> String {
        return text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    // MARK: - 工具

    private func presentFromTop(_ controller: UIViewController) {
        var top: UIViewController = self
        while let presented = top.presentedViewController {
            top = presented
        }
        top.present(controller, animated: true, completion: nil)
    }

    private func showToast(_ text: String) {
        let alert = UIAlertController(title: nil, message: text, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "好", style: .default, handler: nil))
        presentFromTop(alert)
    }
}

// MARK: - WKNavigationDelegate

extension WebViewController: WKNavigationDelegate {

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {

        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }

        let scheme = url.scheme?.lowercased() ?? ""
        let handledInside: Set<String> = ["http", "https", "about", "data", "blob"]
        if !handledInside.contains(scheme) {
            // magnet / tg / mailto / tel / itms-services 等交给系统处理
            decisionHandler(.cancel)
            if scheme != "javascript" && scheme != "file" {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            }
            return
        }

        // target="_blank" 或 window.open 产生的新窗口请求
        if navigationAction.targetFrame == nil {
            decisionHandler(.cancel)
            let isUserTap = navigationAction.navigationType == .linkActivated
            if isUserTap || !Settings.shared.popupGuardEnabled {
                let request = navigationAction.request
                DispatchQueue.main.async {
                    webView.load(request)
                }
            }
            return
        }

        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {

        var disposition = ""
        if let http = navigationResponse.response as? HTTPURLResponse {
            disposition = (http.value(forHTTPHeaderField: "Content-Disposition") ?? "").lowercased()
        }

        let isAttachment = disposition.contains("attachment")
        if isAttachment || !navigationResponse.canShowMIMEType {
            decisionHandler(.download)
        } else {
            decisionHandler(.allow)
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        progressBar.isHidden = false
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        refreshControl.endRefreshing()
        progressBar.setProgress(0, animated: false)
        progressBar.isHidden = true
        updateBarButtons()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        refreshControl.endRefreshing()
        let nsError = error as NSError
        if nsError.code == NSURLErrorCancelled { return }
        showLoadError(error, url: webView.url)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        refreshControl.endRefreshing()
        let nsError = error as NSError
        if nsError.code == NSURLErrorCancelled { return }
        let failingURL = nsError.userInfo[NSURLErrorFailingURLErrorKey] as? URL
        showLoadError(error, url: failingURL ?? webView.url)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }
}

// MARK: - WKUIDelegate

extension WebViewController: WKUIDelegate {

    /// 返回 nil 表示不创建新窗口 —— 弹窗广告到这里就被彻底掐断。
    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        return nil
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "好", style: .default) { _ in completionHandler() })
        presentFromTop(alert)
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler(true) })
        presentFromTop(alert)
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        alert.addTextField { field in field.text = defaultText }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in
            completionHandler(alert.textFields?.first?.text)
        })
        presentFromTop(alert)
    }
}

// MARK: - WKDownloadDelegate

extension WebViewController: WKDownloadDelegate {

    func webView(_ webView: WKWebView,
                 navigationResponse response: WKNavigationResponse,
                 didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView,
                 navigationAction action: WKNavigationAction,
                 didBecome download: WKDownload) {
        download.delegate = self
    }

    func download(_ download: WKDownload,
                  decideDestinationUsing response: URLResponse,
                  suggestedFilename: String,
                  completionHandler: @escaping (URL?) -> Void) {

        let fileManager = FileManager.default
        guard let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first else {
            completionHandler(nil)
            return
        }

        let directory = documents.appendingPathComponent("Downloads", isDirectory: true)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)

        var destination = directory.appendingPathComponent(suggestedFilename)
        if fileManager.fileExists(atPath: destination.path) {
            let base = (suggestedFilename as NSString).deletingPathExtension
            let ext = (suggestedFilename as NSString).pathExtension
            var index = 1
            while fileManager.fileExists(atPath: destination.path) {
                let name = ext.isEmpty ? base + "-" + String(index) : base + "-" + String(index) + "." + ext
                destination = directory.appendingPathComponent(name)
                index += 1
            }
        }
        downloadDestinations[ObjectIdentifier(download)] = destination
        completionHandler(destination)
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let url = downloadDestinations.removeValue(forKey: ObjectIdentifier(download)) else {
            showToast("下载完成，文件已保存到 App 的 Documents/Downloads 目录。")
            return
        }
        let alert = UIAlertController(title: "下载完成",
                                      message: url.lastPathComponent + "\n\n文件已保存到 App 的 Documents/Downloads 目录，可在「文件」App 里找到。",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "分享 / 存储到文件", style: .default) { [weak self] _ in
            self?.shareFile(url)
        })
        alert.addAction(UIAlertAction(title: "好", style: .cancel, handler: nil))
        presentFromTop(alert)
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        downloadDestinations.removeValue(forKey: ObjectIdentifier(download))
        showToast("下载失败：" + error.localizedDescription)
    }

    private func shareFile(_ url: URL) {
        let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        if let popover = activity.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        presentFromTop(activity)
    }
}
