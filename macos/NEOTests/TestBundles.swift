import Foundation

/// The app's localized resources, for rendering both languages in tests (research R15).
enum TestBundles {
  /// The `en.lproj` or `es.lproj` bundle of NEO.app, the test host.
  static func localized(_ language: String) -> Bundle {
    guard let path = Bundle.main.path(forResource: language, ofType: "lproj"),
      let bundle = Bundle(path: path)
    else {
      fatalError("NEO.app has no \(language).lproj; is Localizable.xcstrings in the app target?")
    }
    return bundle
  }

  static let english = localized("en")
  static let spanish = localized("es")
}
