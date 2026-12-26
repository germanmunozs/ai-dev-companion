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

  @Test("middle truncation keeps both ends, with … in the middle, counting characters")
  func middleTruncation() {
    let short = String(repeating: "a", count: 60)
    #expect(PlainText.truncatedMiddle(short, to: 60) == short)
    let path = "/Users/me/" + String(repeating: "x", count: 80) + "/bin/ai-dev"
    let cut = PlainText.truncatedMiddle(path, to: 60)
    #expect(cut.count == 60)
    #expect(cut.hasPrefix("/Users/me/x"))
    #expect(cut.hasSuffix("x/bin/ai-dev"))
    #expect(cut.contains("…"))
    #expect(cut.filter { $0 == "…" }.count == 1)
    #expect(PlainText.truncatedMiddle(String(repeating: "ñ", count: 61), to: 60).count == 60)
  }

  @Test("multiline keeps line breaks and spaces, and makes every other control a space")
  func multiline() {
    #expect(PlainText.multiline("a\n  b\n\nc") == "a\n  b\n\nc")
    #expect(PlainText.multiline("a\r\nb") == "a\nb")
    #expect(PlainText.multiline("a\rb\tc\u{0}d\u{7F}e\u{85}f") == "a b c d e f")
    for character in ["\u{202A}", "\u{202E}", "\u{2066}", "\u{2069}", "\u{2028}", "\u{2029}"] {
      #expect(PlainText.multiline("a\(character)b") == "a b")
    }
    for text in ["", "café ñandú 日本語", "<b>**x**</b> [a](https://example.invalid) %@ $(id)"] {
      #expect(PlainText.multiline(text) == text)
    }
  }
}
