import UIKit
import WebKit

// A website catalog (a library's lending app, say) in a full-screen sheet over the app.
// Sign-ins persist in the default website data store, like Safari's.
final class WebsiteController: UIViewController, WKNavigationDelegate, WKUIDelegate {
  private let url: URL
  private let webView = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
  private var titleObservation: NSKeyValueObservation?

  init(url: URL) {
    self.url = url
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) { nil }

  override func loadView() { view = webView }

  override func viewDidLoad() {
    super.viewDidLoad()
    title = url.host
    navigationItem.leftBarButtonItem = UIBarButtonItem(systemItem: .done, primaryAction: UIAction { [weak self] _ in
      self?.dismiss(animated: true)
    })
    webView.navigationDelegate = self
    webView.uiDelegate = self
    webView.allowsBackForwardNavigationGestures = true
    titleObservation = webView.observe(\.title) { [weak self] webView, _ in
      if let title = webView.title, !title.isEmpty { self?.title = title }
    }
    webView.load(URLRequest(url: url))
  }

  // Web pages only. An app's own scheme (libby://, itms-apps://) would leave CrossPoint
  // Sync, and plain .allow tries a universal link first, which opens the site's app if
  // it is installed. Allow + 2 is WebKit's "allow without trying app link" (what
  // Firefox and Chrome for iOS use).
  func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
    switch action.request.url?.scheme?.lowercased() {
    case "http", "https":
      decisionHandler(WKNavigationActionPolicy(rawValue: WKNavigationActionPolicy.allow.rawValue + 2) ?? .allow)
    case "about", "blob", "data":
      decisionHandler(.allow)
    default:
      decisionHandler(.cancel)
    }
  }

  // Links that open a new window (target=_blank, window.open) open here instead.
  func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
    if action.targetFrame == nil { webView.load(action.request) }
    return nil
  }
}

@_cdecl("crosspoint_open_website")
public func openWebsite(_ rawURL: UnsafePointer<CChar>) {
  guard let url = URL(string: String(cString: rawURL)) else { return }
  let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first { $0.activationState == .foregroundActive }
  guard var top = scene?.keyWindow?.rootViewController else { return }
  while let presented = top.presentedViewController { top = presented }
  let sheet = UINavigationController(rootViewController: WebsiteController(url: url))
  sheet.modalPresentationStyle = .fullScreen
  top.present(sheet, animated: true)
}
