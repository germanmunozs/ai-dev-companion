/// Plain-text rendering of untrusted text from a project or from ai-dev (research R13, FR-020).
public enum PlainText {
  /// Replaces control characters (Unicode `Cc`), bidirectional controls (U+202A–U+202E,
  /// U+2066–U+2069) and line or paragraph separators (U+2028, U+2029) with a space, and collapses runs
  /// of whitespace into one space.
  public static func singleLine(_ text: String) -> String {
    var result = String.UnicodeScalarView()
    var previousWasSpace = false
    for scalar in text.unicodeScalars {
      let isSpace = needsReplacement(scalar) || scalar.properties.isWhitespace
      if isSpace {
        if !previousWasSpace { result.append(" ") }
        previousWasSpace = true
      } else {
        result.append(scalar)
        previousWasSpace = false
      }
    }
    return String(result)
  }

  /// ai-dev's text of several lines (spec 006 research P10): line breaks and spaces stay, and every other
  /// character `singleLine` replaces becomes a space.
  public static func multiline(_ text: String) -> String {
    var result = String.UnicodeScalarView()
    // A Swift character: "\r\n" is one, so it stays one line break.
    for character in text {
      if character == "\r\n" || character == "\n" {
        result.append("\n")
        continue
      }
      for scalar in character.unicodeScalars {
        result.append(needsReplacement(scalar) ? " " : scalar)
      }
    }
    return String(result)
  }

  /// `text` cut to at most `limit` characters (grapheme clusters, not bytes), ending with "…" when
  /// cut.
  public static func truncated(_ text: String, to limit: Int) -> String {
    guard text.count > limit else { return text }
    guard limit > 0 else { return "" }
    return String(text.prefix(limit - 1)) + "…"
  }

  /// `text` cut to at most `limit` characters by removing its middle, replaced with "…"; for paths,
  /// whose start and file name both matter (spec 002 contracts/ui-surface.md).
  public static func truncatedMiddle(_ text: String, to limit: Int) -> String {
    guard text.count > limit else { return text }
    guard limit > 1 else { return limit == 1 ? "…" : "" }
    let kept = limit - 1
    let head = (kept + 1) / 2
    return String(text.prefix(head)) + "…" + String(text.suffix(kept - head))
  }

  private static func needsReplacement(_ scalar: Unicode.Scalar) -> Bool {
    switch scalar.value {
    case 0x202A...0x202E, 0x2066...0x2069, 0x2028, 0x2029: true
    default: scalar.properties.generalCategory == .control
    }
  }
}
