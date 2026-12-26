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
    return fromPath + knownDirectories
  }

  /// Where programs are usually installed, besides `PATH`.
  private var knownDirectories: [String] {
    [(homeDirectory as NSString).appendingPathComponent(".local/bin")] + fixedDirectories
  }

  /// `environment` for ai-dev's processes, with the known folders added to the end of `PATH` (spec 006,
  /// owner's decision of 2026-12-22). ai-dev looks for the agents and Spec Kit in `PATH`, and an app opened
  /// from Finder does not get the terminal's. Last, so they never hide a program `PATH` already gives.
  func childEnvironment(from environment: [String: String]) -> [String: String] {
    var path = (environment["PATH"] ?? "").split(separator: ":").map(String.init)
    if path.isEmpty { path = ["/usr/bin", "/bin", "/usr/sbin", "/sbin"] }
    path += knownDirectories.filter { !path.contains($0) }
    var child = environment
    child["PATH"] = path.joined(separator: ":")
    return child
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
