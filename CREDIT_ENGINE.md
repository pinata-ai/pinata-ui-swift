# Credit engine on iOS

`PinataCreditEngineView` shows the Piñata credit engine, the `credit-engine-pinata` web component,
as a native `UIView`. This guide has everything needed to add it to an app. The marketplace
components of the SDK are in the [README](README.md).

[Partner API reference](https://www.pinata.ai/partners/api/v1/redoc/)

## What it is

The credit engine shows the renter their rent reporting and, when their account has it, their
credit score. The component decides what to show from the renter's account. A renter who has not
finished the credit onboarding goes through it in the same view, and at the end the view shows
their rent reporting.

- **It needs a `userToken`.** There is no anonymous version: without the token the view stays
  empty.
- **It is self-contained.** The onboarding and the credit view happen inside the view, and it
  sends no navigation events, so there is no other screen to open from your app.

## Installation

Requires iOS 15 or higher and version **0.5.0** or later of the SDK. The package is distributed
with Swift Package Manager, straight from the repository.

In Xcode: File > Add Package Dependencies, enter `https://github.com/pinata-ai/pinata-ui-swift`,
keep the rule "Up to Next Major Version" from `0.5.0`, and add the `PinataUI` product to your app
target.

In a `Package.swift`:

```swift
// Package.swift
dependencies: [
  .package(url: "https://github.com/pinata-ai/pinata-ui-swift.git", from: "0.5.0")
],
targets: [
  .target(name: "YourApp", dependencies: [.product(name: "PinataUI", package: "pinata-ui-swift")])
]
```

Then add `NSCameraUsageDescription` to your app's `Info.plist`. The onboarding asks the renter for
files, the iOS picker can offer to take a photo, and iOS closes an app that opens the camera
without that text:

```xml
<key>NSCameraUsageDescription</key>
<string>Take a photo of a document to upload it.</string>
```

## Show the credit engine

Create the view, set the token and call `load()`:

```swift
import PinataUI
import UIKit

final class CreditEngineViewController: UIViewController {
  var token: String?

  override func viewDidLoad() {
    super.viewDidLoad()
    let creditEngine = PinataCreditEngineView(frame: view.bounds)
    creditEngine.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    creditEngine.environment = .sandbox
    creditEngine.userToken = token  // required
    creditEngine.customization.rentReportingTitle = "Rent reporting"
    creditEngine.onError = { message in print("Pinata: \(message)") }
    view.addSubview(creditEngine)
    creditEngine.load()
  }
}
```

In SwiftUI, wrap the view in a `UIViewRepresentable`:

```swift
import PinataUI
import SwiftUI

struct CreditEngineScreen: UIViewRepresentable {
  let token: String

  func makeUIView(context: Context) -> PinataCreditEngineView {
    let creditEngine = PinataCreditEngineView()
    creditEngine.environment = .sandbox
    creditEngine.userToken = token
    creditEngine.load()
    return creditEngine
  }

  func updateUIView(_ uiView: PinataCreditEngineView, context: Context) {}
}
```

## Where the userToken comes from

The view takes the same `userToken` as the web component. Get it on your backend through the
Partner API: `auth/retrieve-token/` for the company token, then `auth/retrieve-user-token/` for
the renter. Send only the user token to the app. Your client ID, key and secret must never ship
inside the app.

## Customization

`creditEngine.customization` is a `CreditEngineCustomization`. Every field is optional:

| Field | What it does | Default |
| --- | --- | --- |
| `rentReportingTitle` | Title of the rent reporting section | "Rent reporting" |
| `creditScoreTitle` | Title of the credit score section | "Your credit score" |
| `currentPageUrl` | The screen that shows the component, used in analytics | "not-informed" |

```swift
creditEngine.customization.rentReportingTitle = "My rent payments"
creditEngine.customization.creditScoreTitle = "My score"
creditEngine.customization.currentPageUrl = "native-app/credit"
```

An empty text counts as not set, so the default applies. Keys the SDK does not type yet go in
`extraCustomization` (a `[String: Any]`); when both set the same key, the typed field wins.

The view also has `errorMessage`: the text the component shows when it fails to load, in place of
its default message.

## Errors

`onError` is called when the component cannot load, for example with an invalid or expired token.
It receives the reason as a string. The component shows its own error message on screen in that
case, or the text you set in `errorMessage`.

## Good to know

- **Environments:** `.production` (default) and `.sandbox` for testing. Use tokens from the same
  environment.
- **Size:** the component fills the view. Give the view a frame or constraints, as with any
  `UIView`. The onboarding has several steps with forms, so give it a screen of its own instead
  of a small card.
- **Properties are read by `load()`.** To change them later, set them and call `load()` again.
- **Single use:** when the view is removed from its superview it destroys its `WKWebView`. To
  show the component again, create a new instance. A screen pushed on top of it does not remove
  it: going back shows the component as it was.
- **File uploads:** when the onboarding asks for a file, such as the lease or a payment proof,
  iOS shows its own picker (photo library, camera or files). It only needs the
  `NSCameraUsageDescription` from the installation.
- **Bank connection:** the credit engine connects the renter's bank with Plaid inside the view.
  A bank that signs in on its own site opens in the in-app Safari view; after the renter finishes
  there and closes it, the component carries on by itself.
- **Links:** pages that leave the component open in an in-app Safari view
  (`SFSafariViewController`). Email and phone links (`mailto:`, `tel:`, `sms:`) open in the
  device's apps.
- **Debugging:** in Debug builds the web view is inspectable from Safari on the Mac
  (Develop > your device or simulator), on iOS 16.4 or later.

## Example app

[pinata-ui-swift-example-app](https://github.com/pinata-ai/pinata-ui-swift-example-app) is a
complete app built with the SDK. Log in with your sandbox credentials and pick **Credit Engine**
in the menu.
