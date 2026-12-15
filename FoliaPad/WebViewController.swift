import UIKit
import WebKit

/// 应用主体：一个全屏 WKWebView，用来承载部署好的 Folia 网页版。
///
/// 交互约定：
/// - 首次启动弹出服务器地址设置（默认社区演示站）。
/// - 页面加载失败时显示原生错误页，可重试或更换地址。
/// - 摇一摇设备，或用三指长按屏幕 0.8 秒，可随时重新打开服务器地址设置。
final class WebViewController: UIViewController {

    private var webView: WKWebView!
    private let progressView = UIProgressView(progressViewStyle: .bar)
    private let errorView = UIView()
    private let errorLabel = UILabel()
    private var progressObservation: NSKeyValueObservation?
    private var didPresentFirstRunDialog = false
    private var currentURL: URL = ServerConfig.currentURL

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    override var canBecomeFirstResponder: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        configureWebView()
        configureProgressView()
        configureErrorView()
        observeProgress()
        installThreeFingerGesture()
        loadServer(ServerConfig.currentURL)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        becomeFirstResponder()
        if !ServerConfig.hasSavedURL && !didPresentFirstRunDialog {
            didPresentFirstRunDialog = true
            presentServerDialog(isFirstRun: true)
        }
    }

    override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        super.motionEnded(motion, with: event)
        if motion == .motionShake {
            presentServerDialog()
        }
    }

    deinit {
        progressObservation?.invalidate()
    }

    // MARK: - WebView

    private func configureWebView() {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.allowsInlineMediaPlayback = true
        configuration.allowsPictureInPictureMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
        configuration.preferences.isElementFullscreenEnabled = true
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.applicationNameForUserAgent = "FoliaPad/1.0"

        webView = WKWebView(frame: .zero, configuration: configuration)
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.backgroundColor = .black
        webView.backgroundColor = .black
        webView.isOpaque = false
        if #available(iOS 16.4, *) {
            webView.isInspectable = true
        }

        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func configureProgressView() {
        progressView.translatesAutoresizingMaskIntoConstraints = false
        progressView.progressTintColor = UIColor(red: 1.0, green: 0.42, blue: 0.36, alpha: 1.0)
        progressView.trackTintColor = .clear
        progressView.isHidden = true
        view.addSubview(progressView)
        NSLayoutConstraint.activate([
            progressView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            progressView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            progressView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            progressView.heightAnchor.constraint(equalToConstant: 2)
        ])
    }

    private func observeProgress() {
        progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] webView, _ in
            let progress = Float(webView.estimatedProgress)
            self?.progressView.setProgress(progress, animated: true)
            self?.progressView.isHidden = (progress >= 1.0 || progress <= 0.0)
        }
    }

    // MARK: - Error overlay

    private func configureErrorView() {
        errorView.translatesAutoresizingMaskIntoConstraints = false
        errorView.backgroundColor = UIColor(red: 0.05, green: 0.04, blue: 0.09, alpha: 1.0)
        errorView.isHidden = true
        view.addSubview(errorView)
        NSLayoutConstraint.activate([
            errorView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            errorView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            errorView.topAnchor.constraint(equalTo: view.topAnchor),
            errorView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        let titleLabel = UILabel()
        titleLabel.text = "无法连接到 Folia 服务器"
        titleLabel.textColor = .white
        titleLabel.font = .systemFont(ofSize: 22, weight: .semibold)
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0

        errorLabel.textColor = UIColor(white: 0.80, alpha: 1.0)
        errorLabel.font = .systemFont(ofSize: 14)
        errorLabel.textAlignment = .center
        errorLabel.numberOfLines = 0

        let addressLabel = UILabel()
        addressLabel.tag = 101
        addressLabel.textColor = UIColor(white: 0.55, alpha: 1.0)
        addressLabel.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        addressLabel.textAlignment = .center
        addressLabel.numberOfLines = 0

        var retryConfig = UIButton.Configuration.filled()
        retryConfig.title = "重试"
        retryConfig.baseBackgroundColor = UIColor(red: 1.0, green: 0.42, blue: 0.36, alpha: 1.0)
        retryConfig.baseForegroundColor = .white
        retryConfig.cornerStyle = .capsule
        retryConfig.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 32, bottom: 12, trailing: 32)
        let retryButton = UIButton(configuration: retryConfig, primaryAction: UIAction { [weak self] _ in
            self?.retryTapped()
        })

        var changeConfig = UIButton.Configuration.gray()
        changeConfig.title = "更换服务器地址"
        changeConfig.cornerStyle = .capsule
        changeConfig.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 32, bottom: 12, trailing: 32)
        let changeButton = UIButton(configuration: changeConfig, primaryAction: UIAction { [weak self] _ in
            self?.changeServerTapped()
        })

        let buttonStack = UIStackView(arrangedSubviews: [retryButton, changeButton])
        buttonStack.axis = .vertical
        buttonStack.spacing = 12
        buttonStack.alignment = .center

        let stack = UIStackView(arrangedSubviews: [titleLabel, errorLabel, addressLabel, buttonStack])
        stack.axis = .vertical
        stack.spacing = 14
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        errorView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: errorView.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: errorView.leadingAnchor, constant: 32),
            stack.trailingAnchor.constraint(equalTo: errorView.trailingAnchor, constant: -32)
        ])
    }

    private func showError(_ message: String) {
        errorLabel.text = message
        (errorView.viewWithTag(101) as? UILabel)?.text = currentURL.absoluteString
        errorView.isHidden = false
    }

    private func hideError() {
        errorView.isHidden = true
    }

    // MARK: - Loading

    private func loadServer(_ url: URL) {
        currentURL = url
        hideError()
        var request = URLRequest(url: url)
        request.cachePolicy = .useProtocolCachePolicy
        request.timeoutInterval = 30
        webView.load(request)
    }

    @objc private func retryTapped() {
        loadServer(currentURL)
    }

    @objc private func changeServerTapped() {
        presentServerDialog()
    }

    // MARK: - Server address dialog

    private func installThreeFingerGesture() {
        let press = UILongPressGestureRecognizer(target: self, action: #selector(handleThreeFingerPress(_:)))
        press.numberOfTouchesRequired = 3
        press.minimumPressDuration = 0.8
        press.cancelsTouchesInView = false
        press.delaysTouchesBegan = false
        press.delaysTouchesEnded = false
        view.addGestureRecognizer(press)
    }

    @objc private func handleThreeFingerPress(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began {
            presentServerDialog()
        }
    }

    private func presentServerDialog(isFirstRun: Bool = false) {
        guard presentedViewController == nil else { return }

        let title = isFirstRun ? "连接 Folia 服务器" : "服务器地址"
        let message = isFirstRun
            ? "输入已部署的 Folia 网页版地址。默认使用社区演示站；汽水音乐等额外音源取决于该服务器是否已接入。"
            : "修改后会重新加载页面。也可以恢复为默认的社区演示站。"

        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addTextField { field in
            field.text = ServerConfig.hasSavedURL
                ? ServerConfig.currentURL.absoluteString
                : ServerConfig.fallbackURLString
            field.placeholder = ServerConfig.fallbackURLString
            field.keyboardType = .URL
            field.autocapitalizationType = .none
            field.autocorrectionType = .no
            field.spellCheckingType = .no
            field.clearButtonMode = .whileEditing
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        if !isFirstRun {
            alert.addAction(UIAlertAction(title: "恢复默认", style: .destructive) { [weak self] _ in
                ServerConfig.reset()
                self?.loadServer(ServerConfig.currentURL)
            })
        }
        alert.addAction(UIAlertAction(title: "打开", style: .default) { [weak self, weak alert] _ in
            guard let self = self else { return }
            let text = alert?.textFields?.first?.text ?? ""
            guard let url = ServerConfig.save(text) else {
                DispatchQueue.main.async {
                    self.presentMessage(title: "地址无效",
                                        message: "请输入完整的网址，例如 https://folia-ce.cn。")
                }
                return
            }
            self.loadServer(url)
        })
        present(alert, animated: true)
    }

    private func presentMessage(title: String, message: String) {
        guard presentedViewController == nil else { return }
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "好", style: .default))
        present(alert, animated: true)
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
        if scheme != "http" && scheme != "https" && scheme != "about" && scheme != "data" && scheme != "blob" {
            // tel:、mailto:、weixin: 等协议交给系统处理。
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            decisionHandler(.cancel)
            return
        }

        if navigationAction.targetFrame == nil {
            // target="_blank" 或 window.open：在当前 WebView 内打开，避免登录/播放流程跳出应用。
            webView.load(navigationAction.request)
            decisionHandler(.cancel)
            return
        }

        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        hideError()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        hideError()
        progressView.isHidden = true
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        handleLoadFailure(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handleLoadFailure(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        loadServer(currentURL)
    }

    private func handleLoadFailure(_ error: Error) {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
            return
        }
        progressView.isHidden = true
        showError(nsError.localizedDescription)
    }
}

// MARK: - WKUIDelegate

extension WebViewController: WKUIDelegate {

    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            var request = URLRequest(url: url)
            request.cachePolicy = .useProtocolCachePolicy
            webView.load(request)
        }
        return nil
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping () -> Void) {
        guard presentedViewController == nil else {
            completionHandler()
            return
        }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "好", style: .default) { _ in completionHandler() })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (Bool) -> Void) {
        guard presentedViewController == nil else {
            completionHandler(false)
            return
        }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "好", style: .default) { _ in completionHandler(true) })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        guard presentedViewController == nil else {
            completionHandler(nil)
            return
        }
        let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        alert.addTextField { field in
            field.text = defaultText
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "好", style: .default) { [weak alert] _ in
            completionHandler(alert?.textFields?.first?.text)
        })
        present(alert, animated: true)
    }
}
