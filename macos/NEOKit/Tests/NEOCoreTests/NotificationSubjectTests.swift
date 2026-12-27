import Foundation
import Testing

@testable import NEOCore

/// Spec 007 data-model.md (*NotificationSubject*).
struct NotificationSubjectTests {
  private static let project = "/Users/dev/Proyecto con ñ"

  /// The bytes too: Swift's `==` ignores how an accent is written.
  private func bytes(_ subject: NotificationSubject?) -> [[UInt8]] {
    switch subject {
    case .reviews(let project, let features): ([project] + features).map { Array($0.utf8) }
    case .agentRunFailed(let project): [Array(project.utf8)]
    case nil: []
    }
  }

  @Test(arguments: [
    NotificationSubject.reviews(project: project, features: ["001-login"]),
    .reviews(
      project: project,
      features: ["caf\u{E9}", "cafe\u{301}", "%@ \u{202E}<b>\n\0", "", "👩‍👩‍👧"]),
    .agentRunFailed(project: project),
  ])
  func survivesTheTrip(_ subject: NotificationSubject) throws {
    // macOS keeps the values as a property list.
    let data = try PropertyListSerialization.data(
      fromPropertyList: subject.userInfo, format: .binary, options: 0)
    let read = try #require(
      try PropertyListSerialization.propertyList(from: data, format: nil) as? [AnyHashable: Any])
    let decoded = NotificationSubject(userInfo: read)
    #expect(decoded == subject)
    #expect(bytes(decoded) == bytes(subject))
  }

  @Test func incompleteOrOfAnotherTypeIsNothing() {
    let valid = NotificationSubject.reviews(project: "/p", features: ["a"]).userInfo
    #expect(NotificationSubject(userInfo: valid) != nil)
    #expect(NotificationSubject(userInfo: [:]) == nil)
    for key in valid.keys {
      var missing: [AnyHashable: Any] = valid
      missing[key] = nil
      #expect(NotificationSubject(userInfo: missing) == nil, "without \(key)")
      for wrong: Any in [7, [7], ["x", 7] as [Any], [String](), "other", ["other": "x"]] {
        // Any text is a valid path.
        if key == "project", wrong is String { continue }
        var changed: [AnyHashable: Any] = valid
        changed[key] = wrong
        #expect(NotificationSubject(userInfo: changed) == nil, "\(key) = \(wrong)")
      }
    }
  }

  @Test func reviewsWithoutFeaturesAreNothing() {
    let empty = NotificationSubject.reviews(project: "/p", features: [])
    #expect(NotificationSubject(userInfo: empty.userInfo) == nil)
  }
}
