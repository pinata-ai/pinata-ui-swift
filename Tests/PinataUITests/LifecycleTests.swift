import UIKit
import XCTest

@testable import PinataUI

final class LifecycleTests: XCTestCase {

  func testLeavingTheWindowKeepsTheViewUsable() {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let screen = UIView(frame: window.bounds)
    let view = PinataMarketplaceWalletView(frame: window.bounds)
    screen.addSubview(view)
    window.addSubview(screen)
    var errors: [String] = []
    view.onError = { errors.append($0) }

    screen.removeFromSuperview()  // like a screen pushed over this one
    XCTAssertNil(view.window)
    view.load()

    XCTAssertEqual(errors, [])
    XCTAssertNotNil(view.webView.superview)
  }

  func testWalletFollowsItsWidthOnlyWhenSizedFromTheContentHeight() {
    let view = PinataMarketplaceWalletView()
    XCTAssertNil(view.componentCustomization())

    view.onContentHeight = { _ in }

    XCTAssertEqual(view.componentCustomization()?["observeWidth"] as? Bool, true)
  }

  func testCreditEngineLoadsItsComponentWithTheTokenTheTextsAndTheErrorMessage() {
    let view = PinataCreditEngineView()
    view.userToken = "token"
    view.errorMessage = "Try again later"
    view.customization.rentReportingTitle = "Rent history"

    XCTAssertEqual(view.componentTag, "credit-engine-pinata")
    XCTAssertNil(view.buildCustomization()["navigationMode"])
    XCTAssertEqual(
      view.elementAttributes(),
      " useFixedHeight=\"false\" usertoken=\"token\" errorMessage=\"Try again later\""
        + " customization='{&quot;rentReportingTitle&quot;:&quot;Rent history&quot;}'")
  }

  func testContentHeightMessageReachesTheCallback() {
    let view = PinataMarketplaceWalletView()
    var heights: [CGFloat] = []
    view.onContentHeight = { heights.append($0) }

    view.handleBridgeMessage("{\"type\":\"pinata-content-height\",\"height\":323}")
    view.handleBridgeMessage("{\"type\":\"pinata-content-height\"}")

    XCTAssertEqual(heights, [323])
  }

  func testRemovingTheViewDestroysIt() {
    let screen = UIView()
    let view = PinataMarketplaceWalletView()
    screen.addSubview(view)
    var errors: [String] = []
    view.onError = { errors.append($0) }

    view.removeFromSuperview()
    view.load()

    XCTAssertEqual(errors.count, 1)
    XCTAssertTrue(errors.first?.contains("create a new instance") == true, errors.description)
    XCTAssertNil(view.webView.superview)
  }
}
