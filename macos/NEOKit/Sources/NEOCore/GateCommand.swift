/// The one command a person's decision runs (spec 008 research H3). The dialog shows this value and
/// `AIDevClient` runs the same one, so what is run is what was shown (FR-005). It is the only place of NEO that
/// names ai-dev's two decisions (gate G5).
public struct GateCommand: Sendable, Equatable {
  /// The absolute path of ai-dev.
  public let executable: String
  public let request: GateRequest

  /// Nil when nothing can be run: `state` is final, there is no approver, a reason to abandon is missing, or
  /// `executable` is not absolute. `approver` and `reason` are as typed: they are cleaned here.
  public init?(
    verb: GateRequest.Verb, executable: String, featureID: String, state: WorkflowState,
    approver: String, reason: String
  ) {
    let approver = GateText.clean(approver)
    let reason = GateText.clean(reason)
    // From a final state there is no next one, and nothing to abandon.
    guard let next = state.next, executable.hasPrefix("/"), !approver.isEmpty,
      verb == .approve || !reason.isEmpty
    else { return nil }
    let target: WorkflowState = verb == .approve ? next : .abandoned
    self.executable = executable
    self.request = GateRequest(
      verb: verb, featureID: featureID, suppliedTarget: target.token, approver: approver,
      reason: reason.isEmpty ? nil : reason)
  }

  /// Exactly what the process receives. ai-dev takes the element after an option as its value, whatever it
  /// looks like, and `--` keeps the feature from being read as an option.
  public var arguments: [String] {
    let decision = request.verb == .approve ? "approve" : "abandon"
    return ["workflow", decision, "--format", "json", "--approver", request.approver]
      + (request.reason.map { ["--reason", $0] } ?? [])
      + ["--", request.featureID, request.suppliedTarget]
  }

  /// The whole command as text, to read it. NEO never runs this text.
  public var display: String {
    ([executable] + arguments).map(GateText.quoted).joined(separator: " ")
  }
}

/// The texts of a decision: what the user types, and how any argument is shown.
public enum GateText {
  /// Typed text as ai-dev will get it: one line, without spaces at its ends or characters that cannot be seen.
  /// The two joiners stay, because other scripts and emoji need them. Empty when nothing can be seen.
  public static func clean(_ text: String) -> String {
    let visible = String(
      String.UnicodeScalarView(
        text.unicodeScalars.filter {
          $0.properties.generalCategory != .format || isJoiner($0) || isDirectionControl($0)
        }))
    // The remaining direction controls become spaces here, as everywhere in NEO.
    let line = PlainText.singleLine(visible)
    guard line.unicodeScalars.contains(where: { $0 != " " && !isJoiner($0) }) else { return "" }
    return line.split(separator: " ").joined(separator: " ")
  }

  /// `argument` as a POSIX shell would need it written, so where each one starts and ends is clear. With
  /// characters that cannot be seen it uses the `$'…'` form and writes them as codes.
  public static func quoted(_ argument: String) -> String {
    let scalars = argument.unicodeScalars
    if !scalars.isEmpty, scalars.allSatisfy(isPlain) { return argument }
    guard scalars.contains(where: isInvisible) else {
      return "'" + scalars.map { $0 == "'" ? #"'\''"# : String($0) }.joined() + "'"
    }
    return "$'" + scalars.map(escaped).joined() + "'"
  }

  private static func escaped(_ scalar: Unicode.Scalar) -> String {
    if scalar == "'" || scalar == "\\" { return "\\" + String(scalar) }
    guard isInvisible(scalar) else { return String(scalar) }
    let code = String(scalar.value, radix: 16, uppercase: true)
    let width = scalar.value > 0xFFFF ? 8 : 4
    return (width == 8 ? "\\U" : "\\u") + String(repeating: "0", count: width - code.count) + code
  }

  /// Safe without quotes in every POSIX shell.
  private static func isPlain(_ scalar: Unicode.Scalar) -> Bool {
    switch scalar {
    case "a"..."z", "A"..."Z", "0"..."9", "@", "%", "+", "=", ":", ",", ".", "/", "_", "-": true
    default: false
    }
  }

  /// Controls, format and private characters, and every separator other than the space.
  private static func isInvisible(_ scalar: Unicode.Scalar) -> Bool {
    switch scalar.properties.generalCategory {
    case .control, .format, .lineSeparator, .paragraphSeparator, .privateUse, .surrogate,
      .unassigned:
      true
    case .spaceSeparator: scalar != " "
    default: false
    }
  }

  private static func isJoiner(_ scalar: Unicode.Scalar) -> Bool {
    scalar.value == 0x200C || scalar.value == 0x200D
  }

  private static func isDirectionControl(_ scalar: Unicode.Scalar) -> Bool {
    switch scalar.value {
    case 0x202A...0x202E, 0x2066...0x2069: true
    default: false
    }
  }
}
