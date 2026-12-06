import Testing

@testable import NEOCore

/// Research R13, FR-020.
struct PlainTextTests {
  @Test("control characters become a space and runs of whitespace collapse")
  func controlCharacters() {
    #expect(PlainText.singleLine("a\nb") == "a b")
    #expect(PlainText.singleLine("a\r\n\tb") == "a b")
    #expect(PlainText.singleLine("a\u{0}b\u{7F}c") == "a b c")
    #expect(PlainText.singleLine("a\u{85}b") == "a b")
    #expect(PlainText.singleLine("a   b") == "a b")
  }

  @Test(
    "bidirectional controls and line or paragraph separators become a space",
    arguments: [
      "\u{202A}", "\u{202B}", "\u{202C}", "\u{202D}", "\u{202E}", "\u{2066}", "\u{2067}",
      "\u{2068}", "\u{2069}", "\u{2028}", "\u{2029}",
    ])
  func bidiAndSeparators(character: String) {
    #expect(PlainText.singleLine("a\(character)b") == "a b")
  }

  @Test("text without such characters is unchanged")
  func unchanged() {
    for text in ["001-notch-prototype", "implemented", "café ñandú 日本語", "a \"quoted\" id", ""] {
      #expect(PlainText.singleLine(text) == text)
    }
  }

  @Test("truncation ends with … and counts characters, not bytes")
  func truncation() {
    let short = String(repeating: "a", count: 60)
    #expect(PlainText.truncated(short, to: 60) == short)

    let long = String(repeating: "ñ", count: 61)
    let cut = PlainText.truncated(long, to: 60)
    #expect(cut.count == 60)
    #expect(cut.hasSuffix("…"))
    #expect(cut == String(repeating: "ñ", count: 59) + "…")

    let emoji = String(repeating: "👩‍💻", count: 70)
    #expect(PlainText.truncated(emoji, to: 60).count == 60)
  }
}
