import SafariServices
import UIKit
import WebKit

/// Base of every Pinata component view: a `WKWebView` around a generated host page with the
/// pinata-ui script and one web component. The host page forwards every `message` from the
/// component's iframes to native (registered once, here), and `window.open` targets
/// (deals, full Pinata account) open in `SFSafariViewController`.
///
/// Configure the properties, then call `load()`. The component reads them on load only;
/// to change them afterwards, set and call `load()` again. The view is single-use: once
/// removed from its superview it destroys its web view, so create a new instance to show it again.
open class PinataComponentView: UIView {

  var componentTag: String { fatalError("Subclasses define the web component tag") }
  /// Wallet and Preview get `navigationMode: "events"`; Full Shopping is the destination.
  var usesEventMode: Bool { true }

  public var environment: PinataEnvironment = .production
  public var userToken: String?
  public var companyName: String?
  public var errorMessage: String?
  /// Escape hatch for `customization` keys the SDK does not type yet; typed values win.
  public var extraCustomization: [String: Any] = [:]
  public var onMarketplaceOpen: ((MarketplaceOpenEvent) -> Void)?
  public var onError: ((String) -> Void)?
  /// Full Shopping consumed a deep link (or the renter declined the consent holding it).
  public var onDetailsConsumed: (() -> Void)?
  /// The Wallet's content height in points, on render and every time it changes.
  public var onContentHeight: ((CGFloat) -> Void)?
  /// Raw passthrough of every message, for events the SDK does not type (RN parity).
  public var onMessage: ((String) -> Void)?

  let webView: WKWebView = {
    let configuration = WKWebViewConfiguration()
    // Deals and "Access your full Pinata account" use window.open(); without this they are dropped.
    configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
    return WKWebView(frame: .zero, configuration: configuration)
  }()

  private let bridge = Bridge()
  /// Web views handed to window.open(); kept until their first navigation is sent to Safari.
  fileprivate var popups: [WKWebView] = []
  private var destroyed = false

  public override init(frame: CGRect) {
    super.init(frame: frame)
    setUp()
  }

  public required init?(coder: NSCoder) {
    super.init(coder: coder)
    setUp()
  }

  private func setUp() {
    bridge.view = self
    webView.configuration.userContentController.add(bridge, name: "PinataBridge")
    webView.navigationDelegate = bridge
    webView.uiDelegate = bridge
    webView.frame = bounds
    webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    addSubview(webView)
    #if DEBUG
      if #available(iOS 16.4, *) { webView.isInspectable = true }  // Safari > Develop
    #endif
  }

  public func load() {
    if destroyed {
      onError?("This view was removed from its superview and destroyed; create a new instance.")
      return
    }
    webView.loadHTMLString(buildHostPage(), baseURL: environment.baseURL)
  }

  // Single use, like the web component: once the host removes the view, create a new instance.
  // Leaving the window is not removal: a screen pushed over this one keeps it alive, so going
  // back shows it as it was (as in the RN library, where the previous screen stays mounted).
  open override func didMoveToSuperview() {
    super.didMoveToSuperview()
    guard superview == nil, !destroyed else { return }
    destroyed = true
    webView.stopLoading()
    webView.navigationDelegate = nil
    webView.uiDelegate = nil
    webView.configuration.userContentController.removeScriptMessageHandler(forName: "PinataBridge")
    webView.removeFromSuperview()
  }

  func handleBridgeMessage(_ data: String) {
    onMessage?(data)
    guard data.hasPrefix("{"),
      let object = try? JSONSerialization.jsonObject(with: Data(data.utf8)) as? [String: Any]
    else { return }
    switch object["type"] as? String {
    case "pinata-marketplace-open":
      onMarketplaceOpen?(.fromJSON(object))
    case "pinata-embed-details-consumed":
      onDetailsConsumed?()
    case "pinata-error":
      onError?(Self.errorDetail(object["detail"]))
    case "pinata-content-height":
      if let height = object["height"] as? NSNumber { onContentHeight?(CGFloat(truncating: height)) }
    default:
      break
    }
  }

  /// `detail` is whatever pinata-ui put in the CustomEvent: a string or an object (kept as JSON).
  static func errorDetail(_ detail: Any?) -> String {
    switch detail {
    case nil, is NSNull: return ""
    case let string as String: return string
    case let object? where JSONSerialization.isValidJSONObject(object): return HostPage.serialize(object)
    case let other?: return "\(other)"
    }
  }

  /// Opens a page outside the component (a deal, the full Pinata account) in Safari.
  fileprivate func openExternally(_ url: URL) {
    if let presenter = presentingViewController {
      let safari = SFSafariViewController(url: url)
      safari.modalPresentationStyle = .overFullScreen
      safari.modalPresentationCapturesStatusBarAppearance = true
      presenter.present(safari, animated: true)
    } else {
      UIApplication.shared.open(url)
    }
  }

  private var presentingViewController: UIViewController? {
    var responder: UIResponder? = self
    while let current = responder {
      if let controller = current as? UIViewController {
        var top = controller
        while let presented = top.presentedViewController { top = presented }
        return top
      }
      responder = current.next
    }
    return nil
  }

  /// The view's typed `customization`, serialized; nil when nothing was set.
  func componentCustomization() -> [String: Any]? { nil }

  func buildCustomization() -> [String: Any] {
    HostPage.buildCustomization(
      extra: extraCustomization, component: componentCustomization(),
      eventMode: usesEventMode, companyName: companyName)
  }

  func elementAttributes() -> String {
    HostPage.buildElementAttributes(
      environment: environment, userToken: userToken, customization: buildCustomization(),
      errorMessage: errorMessage)
  }

  private func buildHostPage() -> String {
    HostPage.buildHostPage(
      scriptURL: environment.scriptURL, componentTag: componentTag, elementAttributes: elementAttributes())
  }
}

/// The web view's delegates, kept out of the view so `WKUserContentController` (which retains
/// its message handlers) never retains the view.
private final class Bridge: NSObject, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {

  weak var view: PinataComponentView?

  func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
    guard let data = message.body as? String else { return }
    view?.handleBridgeMessage(data)
  }

  /// Hands window.open() a web view whose first navigation goes to Safari.
  func webView(
    _ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
    for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures
  ) -> WKWebView? {
    let popup = WKWebView(frame: .zero, configuration: configuration)
    popup.navigationDelegate = self
    view?.popups.append(popup)
    return popup
  }

  func webView(
    _ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
    decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
  ) {
    guard let view, let url = navigationAction.request.url else { return decisionHandler(.allow) }
    if HostPage.opensWithSystem(url) {
      view.popups.removeAll { $0 == webView }
      UIApplication.shared.open(url)
      return decisionHandler(.cancel)
    }
    if view.popups.contains(webView) {
      guard url.scheme?.hasPrefix("http") == true else { return decisionHandler(.allow) }  // about:blank
      view.popups.removeAll { $0 == webView }
      view.openExternally(url)
      return decisionHandler(.cancel)
    }
    // The component's iframes navigate freely; only the host page itself stays in the view.
    guard navigationAction.targetFrame?.isMainFrame != false else { return decisionHandler(.allow) }
    if url.host == view.environment.baseURL.host, url.path.isEmpty || url.path == "/" {
      return decisionHandler(.allow)
    }
    view.openExternally(url)
    decisionHandler(.cancel)
  }
}
