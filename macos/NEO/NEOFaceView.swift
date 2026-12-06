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
    case .idle:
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

/// What the window shows: the placement's black shape and the face of the current status.
@MainActor
@Observable
final class NotchViewModel {
  var placement: Placement?
  var status: NEOStatus = .initial
}

/// The black shape (square top, rounded bottom corners) with the face drawn inside `faceRect`. Black in
/// light and dark appearance; no animation.
struct NEOFaceView: View {
  let model: NotchViewModel
  var renderer: any NEOFaceRenderer = PlaceholderFace()

  var body: some View {
    if let placement = model.placement {
      let radius = placement.cornerRadius
      let faceRect = CGRect(placement.faceRect)
      let state = model.status.state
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
