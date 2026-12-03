// swiftlint:disable:this file_name
// swiftlint:disable all
// swift-format-ignore-file
// swiftformat:disable all
// Generated using tuist — https://github.com/tuist/tuist

import Foundation

// swiftlint:disable superfluous_disable_command file_length implicit_return

// MARK: - Strings

// swiftlint:disable explicit_type_interface function_parameter_count identifier_name line_length
// swiftlint:disable nesting type_body_length type_name
public enum CoreStrings: Sendable {

  public enum Cart: Sendable {
    /// Plural format key: "%#@items@"
    public static func count(_ p1: Int) -> String {
      return CoreStrings.tr("Localizable", "cart.count",p1)
    }
    /// Your cart is empty
    public static let empty = CoreStrings.tr("Localizable", "cart.empty")
    /// Hello, %@! You have %d items.
    public static func greeting(_ p1: Any, _ p2: Int) -> String {
      return CoreStrings.tr("Localizable", "cart.greeting",String(describing: p1), p2)
    }
    /// Your cart
    public static let title = CoreStrings.tr("Localizable", "cart.title")
  }

  public enum Checkout: Sendable {
    /// Pay now
    public static let payNow = CoreStrings.tr("Localizable", "checkout.pay_now")
  }
}
// swiftlint:enable explicit_type_interface function_parameter_count identifier_name line_length
// swiftlint:enable nesting type_body_length type_name

// MARK: - Implementation Details

extension CoreStrings {
  private static func tr(_ table: String, _ key: String, _ args: CVarArg...) -> String {
    let format = Bundle.module.localizedString(forKey: key, value: nil, table: table)
    return String(format: format, locale: Locale.current, arguments: args)
  }
}

// swiftlint:disable convenience_type
// swiftformat:enable all
// swiftlint:enable all
