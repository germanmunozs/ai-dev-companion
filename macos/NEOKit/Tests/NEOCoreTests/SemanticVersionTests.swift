import Testing

@testable import NEOCore

/// data-model.md, *SemanticVersion*; research R9.
struct SemanticVersionTests {
  @Test("parses vMAJOR.MINOR.PATCH[-pre][+build]; the leading v is required")
  func parses() throws {
    let plain = try #require(SemanticVersion("v0.5.2"))
    #expect(plain.major == 0 && plain.minor == 5 && plain.patch == 2)
    #expect(plain.preRelease == nil && plain.build == nil)

    let full = try #require(SemanticVersion("v1.10.3-rc.1+abc.5"))
    #expect(full.major == 1 && full.minor == 10 && full.patch == 3)
    #expect(full.preRelease == "rc.1")
    #expect(full.build == "abc.5")

    let buildOnly = try #require(SemanticVersion("v0.4.0+abc"))
    #expect(buildOnly.preRelease == nil && buildOnly.build == "abc")
  }

  @Test(
    "rejects anything else",
    arguments: [
      "0.5.2", "v0.5", "unknown", "(devel)", "", "v", "v0.5.2-", "v0.5.2+", "v01.2.3", "v1.2.3-01",
      "v1.2.3-a..b", " v1.2.3", "v1.2.3 ", "V1.2.3", "v-1.2.3",
    ])
  func rejects(text: String) {
    #expect(SemanticVersion(text) == nil)
  }

  private func version(_ text: String) -> SemanticVersion {
    SemanticVersion(text)!
  }

  @Test("precedence per Semantic Versioning; build is ignored")
  func precedence() {
    #expect(version("v0.4.0-dev+abc") < version("v0.4.0"))
    #expect(version("v0.5.3-dev+abc") >= version("v0.4.0"))
    #expect(version("v0.3.0") < version("v0.4.0"))
    #expect(version("v0.10.0") > version("v0.9.0"))
    #expect(!(version("v1.0.0+a") < version("v1.0.0+b")))
    #expect(!(version("v1.0.0+b") < version("v1.0.0+a")))
    // The example chain of Semantic Versioning 2.0.0 §11.
    let chain = [
      "v1.0.0-alpha", "v1.0.0-alpha.1", "v1.0.0-alpha.beta", "v1.0.0-beta", "v1.0.0-beta.2",
      "v1.0.0-beta.11", "v1.0.0-rc.1", "v1.0.0",
    ].map(version)
    for (lower, higher) in zip(chain, chain.dropFirst()) {
      #expect(lower < higher, "\(lower) < \(higher)")
    }
  }

  @Test("minimumSupported is v0.4.0; a pre-release of it is rejected, a later one accepted")
  func minimumSupported() {
    #expect(SemanticVersion.minimumSupported == version("v0.4.0"))
    #expect(!(version("v0.4.0-dev+abc") >= SemanticVersion.minimumSupported))
    #expect(version("v0.5.3-dev+abc") >= SemanticVersion.minimumSupported)
  }
}
