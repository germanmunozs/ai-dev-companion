import NEOCore
import SwiftUI

/// Draws NEO's face for a state into a rectangle. The placeholder below is replaced by the final art
/// (ANP-11, ANP-12) without touching the state engine (research R12).
protocol NEOFaceRenderer: Sendable {
  func draw(_ state: NEOState, in rect: CGRect, context: inout GraphicsContext)
}

/// The vector placeholder of research R12: white on black, static, shapes (not colors) tell the
/// states apart (FR-018).
struct PlaceholderFace: NEOFaceRenderer {
  func draw(_ state: NEOState, in rect: CGRect, context: inout GraphicsContext) {
    switch state {
    case .suggesting:
      drawSuggesting(in: rect, context: &context)
    case .unwell:
      drawUnwell(in: rect, context: &context)
    case .celebrating:
      drawCelebrating(in: rect, context: &context)
    // The app cannot reach the agent states yet (spec 004 FR-008). ANP-24 MUST give each a face
    // distinguishable without color before the app can reach them (constitution V); until then they
    // draw like Reposo.
    case .idle, .worried, .working, .satisfied:
      drawIdle(in: rect, context: &context)
    case .awaitingReview:
      drawAwaitingReview(in: rect, context: &context)
    case .unknown:
      drawUnknown(in: rect, context: &context)
    }
  }

  private let ink = GraphicsContext.Shading.color(.white)

  private func point(_ x: Double, _ y: Double, in rect: CGRect) -> CGPoint {
    CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
  }

  private func circle(center: CGPoint, radius: Double) -> Path {
    Path(
      ellipseIn: CGRect(
        x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius))
  }

  private func stroke(_ path: Path, in rect: CGRect, context: inout GraphicsContext) {
    context.stroke(
      path, with: ink, style: StrokeStyle(lineWidth: max(1, rect.width * 0.08), lineCap: .round))
  }

  /// *Idle*: round open eyes, soft smile.
  private func drawIdle(in rect: CGRect, context: inout GraphicsContext) {
    let radius = rect.width * 0.11
    context.fill(circle(center: point(0.3, 0.38, in: rect), radius: radius), with: ink)
    context.fill(circle(center: point(0.7, 0.38, in: rect), radius: radius), with: ink)
    var smile = Path()
    smile.move(to: point(0.3, 0.66, in: rect))
    smile.addQuadCurve(to: point(0.7, 0.66, in: rect), control: point(0.5, 0.82, in: rect))
    stroke(smile, in: rect, context: &context)
  }

  /// *Waiting for review*: eyes looking up-right, exclamation mark beside the face.
  private func drawAwaitingReview(in rect: CGRect, context: inout GraphicsContext) {
    let face = CGRect(x: rect.minX, y: rect.minY, width: rect.width * 0.78, height: rect.height)
    let eyeRadius = face.width * 0.15
    let pupilRadius = eyeRadius * 0.5
    for x in [0.3, 0.72] {
      let center = point(x, 0.42, in: face)
      context.fill(circle(center: center, radius: eyeRadius), with: ink)
      // Pupils pushed toward the upper right (SwiftUI's y grows downwards).
      let pupil = CGPoint(x: center.x + eyeRadius * 0.4, y: center.y - eyeRadius * 0.4)
      context.fill(circle(center: pupil, radius: pupilRadius), with: .color(.black))
    }
    var mouth = Path()
    mouth.move(to: point(0.38, 0.72, in: face))
    mouth.addLine(to: point(0.62, 0.72, in: face))
    stroke(mouth, in: face, context: &context)
    // Exclamation mark in the right part of the rectangle.
    let markX = rect.minX + rect.width * 0.9
    var bar = Path()
    bar.move(to: CGPoint(x: markX, y: rect.minY + rect.height * 0.18))
    bar.addLine(to: CGPoint(x: markX, y: rect.minY + rect.height * 0.62))
    stroke(bar, in: rect, context: &context)
    context.fill(
      circle(
        center: CGPoint(x: markX, y: rect.minY + rect.height * 0.82), radius: rect.width * 0.05),
      with: ink)
  }

  /// *Suggesting* (spec 004 research E9): one eyebrow raised over open eyes, a half smile, and an
  /// arrow pointing right beside the face.
  private func drawSuggesting(in rect: CGRect, context: inout GraphicsContext) {
    let face = CGRect(x: rect.minX, y: rect.minY, width: rect.width * 0.74, height: rect.height)
    let radius = face.width * 0.13
    context.fill(circle(center: point(0.3, 0.45, in: face), radius: radius), with: ink)
    context.fill(circle(center: point(0.72, 0.45, in: face), radius: radius), with: ink)
    // The raised eyebrow over the right eye.
    var brow = Path()
    brow.move(to: point(0.56, 0.2, in: face))
    brow.addQuadCurve(to: point(0.88, 0.14, in: face), control: point(0.72, 0.02, in: face))
    stroke(brow, in: face, context: &context)
    // A half smile, rising to the right.
    var mouth = Path()
    mouth.move(to: point(0.36, 0.76, in: face))
    mouth.addQuadCurve(to: point(0.7, 0.68, in: face), control: point(0.56, 0.84, in: face))
    stroke(mouth, in: face, context: &context)
    // The arrow in the right part of the rectangle.
    let y = rect.minY + rect.height * 0.5
    let start = rect.minX + rect.width * 0.8
    let end = rect.minX + rect.width * 0.98
    let head = rect.width * 0.08
    var arrow = Path()
    arrow.move(to: CGPoint(x: start, y: y))
    arrow.addLine(to: CGPoint(x: end, y: y))
    arrow.move(to: CGPoint(x: end - head, y: y - head))
    arrow.addLine(to: CGPoint(x: end, y: y))
    arrow.addLine(to: CGPoint(x: end - head, y: y + head))
    stroke(arrow, in: rect, context: &context)
  }

  /// *Unwell* (spec 004 research E9): drooping half-closed eyes and a wavy mouth.
  private func drawUnwell(in rect: CGRect, context: inout GraphicsContext) {
    // Each eye is a lid line sloping down to the outside, with the lower half of the eye under it.
    for (inner, outer) in [(0.4, 0.18), (0.6, 0.82)] {
      var lid = Path()
      lid.move(to: point(inner, 0.36, in: rect))
      lid.addLine(to: point(outer, 0.44, in: rect))
      stroke(lid, in: rect, context: &context)
      var eye = Path()
      let center = point((inner + outer) / 2, 0.44, in: rect)
      eye.addArc(
        center: center, radius: rect.width * 0.08, startAngle: .degrees(0),
        endAngle: .degrees(180), clockwise: false)
      eye.closeSubpath()
      context.fill(eye, with: ink)
    }
    // A wavy mouth: three small waves.
    var mouth = Path()
    mouth.move(to: point(0.26, 0.72, in: rect))
    for index in 0..<3 {
      let start = 0.26 + Double(index) * 0.16
      let crest = index % 2 == 0 ? 0.64 : 0.8
      mouth.addQuadCurve(
        to: point(start + 0.16, 0.72, in: rect), control: point(start + 0.08, crest, in: rect))
    }
    stroke(mouth, in: rect, context: &context)
  }

  /// *Celebrating* (spec 004 research E9): closed happy eyes (upward arcs), a wide open smile and
  /// sparks in the upper corners. Static: no animation in this feature.
  private func drawCelebrating(in rect: CGRect, context: inout GraphicsContext) {
    for x in [0.3, 0.7] {
      var eye = Path()
      eye.move(to: point(x - 0.12, 0.44, in: rect))
      eye.addQuadCurve(to: point(x + 0.12, 0.44, in: rect), control: point(x, 0.26, in: rect))
      stroke(eye, in: rect, context: &context)
    }
    // A wide open smile, filled.
    var smile = Path()
    smile.move(to: point(0.2, 0.6, in: rect))
    smile.addQuadCurve(to: point(0.8, 0.6, in: rect), control: point(0.5, 1.0, in: rect))
    smile.closeSubpath()
    context.fill(smile, with: ink)
    // Two four-point sparks.
    for (x, y) in [(0.06, 0.1), (0.94, 0.1)] {
      let center = point(x, y, in: rect)
      let arm = rect.width * 0.07
      var spark = Path()
      spark.move(to: CGPoint(x: center.x - arm, y: center.y))
      spark.addLine(to: CGPoint(x: center.x + arm, y: center.y))
      spark.move(to: CGPoint(x: center.x, y: center.y - arm))
      spark.addLine(to: CGPoint(x: center.x, y: center.y + arm))
      stroke(spark, in: rect, context: &context)
    }
  }

  /// *Unknown*: a question mark for one eye, flat mouth.
  private func drawUnknown(in rect: CGRect, context: inout GraphicsContext) {
    context.fill(circle(center: point(0.3, 0.38, in: rect), radius: rect.width * 0.11), with: ink)
    var question = Path()
    let center = point(0.7, 0.3, in: rect)
    let radius = rect.width * 0.1
    question.addArc(
      center: center, radius: radius, startAngle: .degrees(200), endAngle: .degrees(90),
      clockwise: false)
    question.addLine(to: CGPoint(x: center.x, y: center.y + radius * 1.6))
    stroke(question, in: rect, context: &context)
    context.fill(
      circle(
        center: CGPoint(x: center.x, y: center.y + radius * 2.6), radius: rect.width * 0.045),
      with: ink)
    var mouth = Path()
    mouth.move(to: point(0.32, 0.74, in: rect))
    mouth.addLine(to: point(0.68, 0.74, in: rect))
    stroke(mouth, in: rect, context: &context)
  }
}

/// The black shape (square top, rounded bottom corners) with the face drawn inside `faceRect`. Black in
/// light and dark appearance; no animation.
struct NEOFaceView: View {
  let model: NEOViewModel
  var renderer: any NEOFaceRenderer = PlaceholderFace()

  var body: some View {
    if let placement = model.placement {
      let radius = placement.cornerRadius
      let faceRect = CGRect(placement.faceRect)
      let state = model.faceState
      ZStack {
        UnevenRoundedRectangle(
          topLeadingRadius: 0, bottomLeadingRadius: radius, bottomTrailingRadius: radius,
          topTrailingRadius: 0, style: .continuous
        )
        .fill(Color.black)
        Canvas { context, _ in
          renderer.draw(state, in: faceRect, context: &context)
        }
      }
      .environment(\.colorScheme, .dark)
      // NEOHostingView is the one accessibility element (FR-019); the drawing adds none.
      .accessibilityHidden(true)
    }
  }
}
