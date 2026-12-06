import Foundation
import NEOCore
import Testing

@testable import NEO

/// FR-024, contracts/ui-surface.md (*Status text*) and data-model.md (*UnknownReason*): every status in
/// English and Spanish, values from ai-dev inserted verbatim after plain-text sanitization.
struct StatusTextTests {
  private let english = StatusText(bundle: TestBundles.english)
  private let spanish = StatusText(bundle: TestBundles.spanish)

  private func unknown(_ reason: UnknownReason, featureID: String? = nil) -> NEOStatus {
    NEOStatus(state: .unknown, featureID: featureID, reason: reason)
  }

  @Test("waiting for review")
  func waiting() {
    let status = NEOStatus(
      state: .awaitingReview, featureID: "004-login", workflowState: "implemented")
    #expect(english.full(status) == "004-login is waiting for your review")
    #expect(spanish.full(status) == "004-login espera tu revisión")
  }

  @Test(
    "idle, with each of the six states verbatim",
    arguments: ["draft", "specified", "planned", "tasked", "approved", "abandoned"])
  func idle(state: String) {
    let status = NEOStatus(state: .idle, featureID: "004-login", workflowState: state)
    #expect(english.full(status) == "004-login is \(state) — nothing to do")
    #expect(spanish.full(status) == "004-login está en \(state): nada que hacer")
  }

  @Test("every unknown reason, in English and Spanish")
  func reasons() {
    let cases: [(UnknownReason, String, String)] = [
      (.nothingChosen, "Choose a project and a feature", "Elige un proyecto y una feature"),
      (
        .projectFolderMissing, "Project folder not found",
        "No se encuentra la carpeta del proyecto"
      ),
      (.aiDevNotFound, "ai-dev was not found", "No se encontró ai-dev"),
      (
        .aiDevTooOld(found: "v0.3.0"), "ai-dev v0.3.0 is older than v0.4.0",
        "ai-dev v0.3.0 es anterior a v0.4.0"
      ),
      (
        .aiDevVersionUnreadable, "Could not read the ai-dev version",
        "No se pudo leer la versión de ai-dev"
      ),
      (
        .featureUnknown(id: "004-login"), "004-login does not exist in this project",
        "004-login no existe en este proyecto"
      ),
      (
        .stateInvalid(id: "004-login"), "The workflow state of 004-login is invalid",
        "El estado de workflow de 004-login no es válido"
      ),
      (
        .aiDevFailed(exitCode: 2), "ai-dev failed (exit code 2)",
        "ai-dev falló (código de salida 2)"
      ),
      (
        .aiDevFailed(exitCode: -1), "ai-dev failed (exit code -1)",
        "ai-dev falló (código de salida -1)"
      ),
      (
        .unreadableOutput, "ai-dev returned output NEO cannot read",
        "ai-dev devolvió una salida que NEO no puede leer"
      ),
      (.timedOut, "ai-dev did not respond", "ai-dev no respondió"),
    ]
    for (reason, englishText, spanishText) in cases {
      #expect(english.full(unknown(reason)) == englishText)
      #expect(spanish.full(unknown(reason)) == spanishText)
    }
  }

  @Test("ids and state names appear as one plain line, not translated")
  func plainText() {
    let id = "evil\nid\u{202E}txt"
    #expect(
      english.full(unknown(.featureUnknown(id: id))) == "evil id txt does not exist in this project"
    )
    let status = NEOStatus(state: .idle, featureID: "a\u{2028}b", workflowState: "draft")
    #expect(spanish.full(status) == "a b está en draft: nada que hacer")
    #expect(
      english.full(unknown(.aiDevTooOld(found: "v0.3.0\n(x)")))
        == "ai-dev v0.3.0 (x) is older than v0.4.0")
  }

  @Test("the menu variant is cut to 60 characters with …; the VoiceOver variant never is")
  func variants() {
    let id = String(repeating: "x", count: 80)
    let status = NEOStatus(state: .awaitingReview, featureID: id, workflowState: "implemented")
    let menu = english.menu(status)
    #expect(menu.count == 60)
    #expect(menu.hasSuffix("…"))
    #expect(english.full(status) == "\(id) is waiting for your review")
    let short = unknown(.timedOut)
    #expect(english.menu(short) == english.full(short))
  }
}
