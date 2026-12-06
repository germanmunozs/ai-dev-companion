import Foundation

/// Finds the ai-dev executable (research R8, FR-012): the first regular, executable file named
/// `ai-dev` (a symbolic link to one counts) in each directory of NEO's own process `PATH`, then
/// `~/.local/bin`, `/opt/homebrew/bin`, `/usr/local/bin`. Empty and relative `PATH` entries are skipped.
public struct AIDevLocator: Sendable {
  public static let defaultFixedDirectories = ["/opt/homebrew/bin", "/usr/local/bin"]

  public var searchPath: String?
  public var homeDirectory: String
  public var fixedDirectories: [String]

  public init(
    searchPath: String? = ProcessInfo.processInfo.environment["PATH"],
    homeDirectory: String = NSHomeDirectory(),
    fixedDirectories: [String] = AIDevLocator.defaultFixedDirectories
  ) {
    self.searchPath = searchPath
    self.homeDirectory = homeDirectory
    self.fixedDirectories = fixedDirectories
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
