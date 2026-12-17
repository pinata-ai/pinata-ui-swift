import UIKit

public final class PinataCreditEngineView: PinataComponentView {

  override var componentTag: String { "credit-engine-pinata" }
  override var usesEventMode: Bool { false }

  public var customization = CreditEngineCustomization()

  override func componentCustomization() -> [String: Any]? { customization.toJSON() }
}
