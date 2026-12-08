/// A version as ai-dev prints it: `vMAJOR.MINOR.PATCH[-pre][+build]` (data-model.md, research R9).
/// Ordered by Semantic Versioning 2.0.0 precedence; `build` is ignored when comparing.
public struct SemanticVersion: Sendable, CustomStringConvertible {
  public var major: Int
  public var minor: Int
  public var patch: Int
  public var preRelease: String?
  public var build: String?

  /// The oldest ai-dev NEO supports: the first release with `watch` (CLAUDE.md §4).
  public static let minimumSupported = SemanticVersion(major: 0, minor: 4, patch: 0)

  public init(major: Int, minor: Int, patch: Int, preRelease: String? = nil, build: String? = nil) {
    self.major = major
    self.minor = minor
    self.patch = patch
    self.preRelease = preRelease
    self.build = build
  }

  /// Parses `vMAJOR.MINOR.PATCH[-pre][+build]`; the leading `v` is required.
  public init?(_ text: String) {
    guard text.hasPrefix("v") else { return nil }
    var rest = Substring(text.dropFirst())
    var build: String?
    if let plus = rest.firstIndex(of: "+") {
      let value = rest[rest.index(after: plus)...]
      guard Self.validIdentifiers(value, numericLeadingZeroAllowed: true) else { return nil }
      build = String(value)
      rest = rest[..<plus]
    }
    var preRelease: String?
    if let dash = rest.firstIndex(of: "-") {
      let value = rest[rest.index(after: dash)...]
      guard Self.validIdentifiers(value, numericLeadingZeroAllowed: false) else { return nil }
      preRelease = String(value)
      rest = rest[..<dash]
    }
    let core = rest.split(separator: ".", omittingEmptySubsequences: false)
    guard core.count == 3,
      let major = Self.numeric(core[0]), let minor = Self.numeric(core[1]),
      let patch = Self.numeric(core[2])
    else { return nil }
    self.init(major: major, minor: minor, patch: patch, preRelease: preRelease, build: build)
  }

  public var description: String {
    var text = "v\(major).\(minor).\(patch)"
    if let preRelease { text += "-\(preRelease)" }
    if let build { text += "+\(build)" }
    return text
  }

  /// A numeric identifier: ASCII digits, no leading zero unless it is `0`.
  private static func numeric(_ text: Substring) -> Int? {
    guard !text.isEmpty, text.allSatisfy(\.isASCIIDigit),
      text == "0" || text.first != "0"
    else { return nil }
    return Int(text)
  }

  /// Dot-separated, non-empty identifiers of `[0-9A-Za-z-]`.
  private static func validIdentifiers(_ text: Substring, numericLeadingZeroAllowed: Bool) -> Bool {
    let parts = text.split(separator: ".", omittingEmptySubsequences: false)
    return !parts.isEmpty
      && parts.allSatisfy { part in
        guard !part.isEmpty, part.allSatisfy({ $0.isASCIIDigit || $0.isASCIILetter || $0 == "-" })
        else { return false }
        if !numericLeadingZeroAllowed, part.allSatisfy(\.isASCIIDigit) {
          return numeric(part) != nil
        }
        return true
      }
  }
}

extension SemanticVersion: Equatable {
  /// Equal in precedence: `build` is ignored.
  public static func == (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
    lhs.major == rhs.major && lhs.minor == rhs.minor && lhs.patch == rhs.patch
      && lhs.preRelease == rhs.preRelease
  }
}

extension SemanticVersion: Comparable {
  public static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
    if lhs.major != rhs.major { return lhs.major < rhs.major }
    if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
    if lhs.patch != rhs.patch { return lhs.patch < rhs.patch }
    switch (lhs.preRelease, rhs.preRelease) {
    case (nil, nil), (nil, _?): return false
    case (_?, nil): return true
    case (let left?, let right?): return preReleaseLess(left, right)
    }
  }

  /// Semantic Versioning §11.4: identifiers compared one by one; numeric ones numerically and lower
  /// than alphanumeric ones; a shorter list that is a prefix of a longer one is lower.
  private static func preReleaseLess(_ lhs: String, _ rhs: String) -> Bool {
    let left = lhs.split(separator: ".")
    let right = rhs.split(separator: ".")
    for (a, b) in zip(left, right) where a != b {
      switch (Int(a), Int(b)) {
      case (let x?, let y?): return x < y
      case (_?, nil): return true
      case (nil, _?): return false
      case (nil, nil): return a < b
      }
    }
    return left.count < right.count
  }
}

extension Character {
  fileprivate var isASCIIDigit: Bool { isASCII && isNumber }
  fileprivate var isASCIILetter: Bool { isASCII && isLetter }
}
