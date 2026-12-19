import AppKit
import NEOCore
import SwiftUI
import Testing

@testable import NEO

/// Spec 004 FR-012, SC-006 and research E9: every face the app can show differs from the others in
/// shape, not only in color. The faces are drawn white on black and compared as grayscale pixels.
///
/// With `NEO_FACE_EVIDENCE_DIR` set (from `xcodebuild`, `TEST_RUNNER_NEO_FACE_EVIDENCE_DIR`), the
/// grayscale faces are also written there as PNG files, for the evidence of tasks T022, T027 and T034.
@MainActor
struct PlaceholderFaceTests {
  /// The states the app can show with a face of their own.
  static let shownStates: [NEOState] = [
    .idle, .awaitingReview, .unknown, .suggesting, .unwell, .celebrating,
  ]

  private static let side = 96

  /// The face of `state`, drawn by `PlaceholderFace` on black, as 8-bit grayscale pixels.
  private func grayscalePixels(_ state: NEOState) throws -> (pixels: [UInt8], image: CGImage) {
    let side = CGFloat(Self.side)
    let view = Canvas { context, _ in
      context.fill(Path(CGRect(x: 0, y: 0, width: side, height: side)), with: .color(.black))
      PlaceholderFace().draw(
        state, in: CGRect(x: 8, y: 8, width: side - 16, height: side - 16), context: &context)
    }
    .frame(width: side, height: side)
    let renderer = ImageRenderer(content: view)
    renderer.scale = 1
    let rendered = try #require(renderer.cgImage)
    var pixels = [UInt8](repeating: 0, count: Self.side * Self.side)
    let gray = try #require(
      CGContext(
        data: &pixels, width: Self.side, height: Self.side, bitsPerComponent: 8,
        bytesPerRow: Self.side, space: CGColorSpaceCreateDeviceGray(),
        bitmapInfo: CGImageAlphaInfo.none.rawValue))
    gray.draw(rendered, in: CGRect(x: 0, y: 0, width: Self.side, height: Self.side))
    let image = try #require(gray.makeImage())
    return (pixels, image)
  }

  @Test("every shown face differs from every other in grayscale")
  func distinct() throws {
    var faces: [(NEOState, [UInt8])] = []
    for state in Self.shownStates {
      let (pixels, image) = try grayscalePixels(state)
      // Something is drawn.
      #expect(pixels.contains { $0 > 128 }, "\(state)")
      faces.append((state, pixels))
      try writeEvidence(image, name: "\(state)")
    }
    for (index, first) in faces.enumerated() {
      for second in faces.dropFirst(index + 1) {
        let differing = zip(first.1, second.1).filter { abs(Int($0) - Int($1)) > 64 }.count
        // At least 2 % of the pixels differ clearly.
        #expect(
          differing > Self.side * Self.side / 50, "\(first.0) and \(second.0) look the same")
      }
    }
  }

  private func writeEvidence(_ image: CGImage, name: String) throws {
    guard let directory = ProcessInfo.processInfo.environment["NEO_FACE_EVIDENCE_DIR"] else {
      return
    }
    let bitmap = NSBitmapImageRep(cgImage: image)
    let data = try #require(bitmap.representation(using: .png, properties: [:]))
    try data.write(to: URL(fileURLWithPath: directory).appending(path: "face-\(name)-gray.png"))
  }
}
