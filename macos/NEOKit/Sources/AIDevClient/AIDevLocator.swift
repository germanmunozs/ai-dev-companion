import Foundation
import NEOCore

/// Finds the ai-dev executable (research R8, FR-012): the first regular, executable file named
/// `ai-dev` (a symbolic link to one counts) in each directory of NEO's own process `PATH`, then
/// `~/.local/bin`, `/opt/homebrew/bin`, `/usr/local/bin`. Empty and relative `PATH` entries are skipped.
public struct AIDevLocator: Sendable {
  public static let defaultFixedDirectories = ["/opt/homebrew/bin", "/usr/local/bin"]

  public var searchPath: String?
  public var homeDirectory: String
  public var fixedDirectories: [String]
  /// The ai-dev chosen by hand (spec 002 research W8). When set and not empty, only that file is
  /// considered, never the search list (Q2).
  public var manualPath: String?

  public init(
    searchPath: String? = ProcessInfo.processInfo.environment["PATH"],
    homeDirectory: String = NSHomeDirectory(),
    fixedDirectories: [String] = AIDevLocator.defaultFixedDirectories,
    manualPath: String? = nil
  ) {
    self.searchPath = searchPath
    self.homeDirectory = homeDirectory
    self.fixedDirectories = fixedDirectories
    self.manualPath = manualPath
  }

  /// The result of `resolve()`.
  public enum LocateResult: Sendable, Equatable {
    case found(URL, AIDevSource)
    case notFound
    /// The manual path is relative, missing, not a regular file or not executable.
    case manualUnusable(String)
  }

  /// The manual path when one is set, otherwise the automatic search.
  public func resolve() -> LocateResult {
    if let manualPath, !manualPath.isEmpty {
      guard manualPath.hasPrefix("/"), Self.isRegularExecutable(manualPath) else {
        return .manualUnusable(manualPath)
      }
      return .found(URL(fileURLWithPath: manualPath), .manual(path: manualPath))
    }
    return locate().map { .found($0, .automatic) } ?? .notFound
  }

  /// The directories searched, in order.
  public var directories: [String] {
    let fromPath = (searchPath ?? "").split(separator: ":", omittingEmptySubsequences: true)
      .map(String.init)
      .filter { $0.hasPrefix("/") }
    let home = (homeDirectory as NSString).appendingPathComponent(".local/bin")
    return fromPath + [home] + fixedDirectories
  }

  /// The absolute path of the first match, or nil.
  public func locate() -> URL? {
    for directory in directories {
      let candidate = (directory as NSString).appendingPathComponent("ai-dev")
      if Self.isRegularExecutable(candidate) {
        return URL(fileURLWithPath: candidate)
      }
    }
    return nil
  }

  /// Follows symbolic links; true for a regular file this process may execute.
  static func isRegularExecutable(_ path: String) -> Bool {
    let resolved = (path as NSString).resolvingSymlinksInPath
    guard let attributes = try? FileManager.default.attributesOfItem(atPath: resolved),
      attributes[.type] as? FileAttributeType == .typeRegular
    else { return false }
    return FileManager.default.isExecutableFile(atPath: resolved)
  }
}
