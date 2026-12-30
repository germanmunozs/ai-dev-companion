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
      (.nothingChosen, "Choose a project", "Elige un proyecto"),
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
      (
        .projectUnreadable(detail: "cannot read specs:\npermission denied"),
        "ai-dev cannot read the project: cannot read specs: permission denied",
        "ai-dev no puede leer el proyecto: cannot read specs: permission denied"
      ),
      (
        .projectUnreadable(detail: nil), "ai-dev cannot read the project",
        "ai-dev no puede leer el proyecto"
      ),
      (
        .projectUnreadable(detail: " \n"), "ai-dev cannot read the project",
        "ai-dev no puede leer el proyecto"
      ),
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

  // MARK: Update mode line (spec 002, contracts/ui-surface.md)

  @Test("the seven update modes in English and Spanish")
  func modes() {
    let cases: [(UpdateMode, String, String)] = [
      (.live, "Live updates: on", "Actualización en vivo: activa"),
      (.starting, "Live updates: starting…", "Actualización en vivo: iniciando…"),
      (
        .restarting(attempt: 3), "Live updates: reconnecting; checking every 30 s",
        "Actualización en vivo: reconectando; consulta cada 30 s"
      ),
      (
        .unavailable(detail: "limit reached", remedy: "raise it"),
        "Live updates unavailable: limit reached raise it; checking every 30 s",
        "Actualización en vivo no disponible: limit reached raise it; consulta cada 30 s"
      ),
      (
        .unsupported, "This ai-dev has no live updates; checking every 30 s",
        "Este ai-dev no tiene actualización en vivo; consulta cada 30 s"
      ),
      (
        .notRetried(.projectGone), "Live updates stopped for this project; checking every 30 s",
        "Actualización en vivo detenida para este proyecto; consulta cada 30 s"
      ),
      (
        .notRetried(.rejected), "Live updates stopped for this project; checking every 30 s",
        "Actualización en vivo detenida para este proyecto; consulta cada 30 s"
      ),
      (.off, "Live updates: off", "Actualización en vivo: desactivada"),
    ]
    for (mode, englishText, spanishText) in cases {
      #expect(english.mode(mode) == englishText)
      #expect(spanish.mode(mode) == spanishText)
    }
  }

  @Test("detail and remedy are omitted when absent and inserted as plain text")
  func unavailableParts() {
    #expect(
      english.mode(.unavailable(detail: "only detail", remedy: nil))
        == "Live updates unavailable: only detail; checking every 30 s")
    #expect(
      spanish.mode(.unavailable(detail: nil, remedy: "only remedy"))
        == "Actualización en vivo no disponible: only remedy; consulta cada 30 s")
    #expect(
      english.mode(.unavailable(detail: nil, remedy: nil))
        == "Live updates unavailable; checking every 30 s")
    #expect(
      spanish.mode(.unavailable(detail: nil, remedy: nil))
        == "Actualización en vivo no disponible; consulta cada 30 s")
    #expect(
      english.mode(.unavailable(detail: "a\nb\u{202E}c", remedy: "%@ %d"))
        == "Live updates unavailable: a b c %@ %d; checking every 30 s")
  }

  // MARK: ai-dev line and the manual path reason (spec 002 contracts/ui-surface.md)

  @Test("the ai-dev line in English and Spanish")
  func aiDevLine() {
    let path = "/usr/local/bin/ai-dev"
    let cases: [(AIDevInUse?, String, String)] = [
      (
        AIDevInUse(path: path, version: "v0.5.2", source: .automatic, usable: true),
        "ai-dev: /usr/local/bin/ai-dev (v0.5.2, found automatically)",
        "ai-dev: /usr/local/bin/ai-dev (v0.5.2, encontrado automáticamente)"
      ),
      (
        AIDevInUse(path: path, version: "v0.5.2", source: .manual(path: path), usable: true),
        "ai-dev: /usr/local/bin/ai-dev (v0.5.2, set by hand)",
        "ai-dev: /usr/local/bin/ai-dev (v0.5.2, fijado a mano)"
      ),
      (
        AIDevInUse(path: path, version: nil, source: .manual(path: path), usable: false),
        "ai-dev: /usr/local/bin/ai-dev (set by hand, cannot run)",
        "ai-dev: /usr/local/bin/ai-dev (fijado a mano, no se puede ejecutar)"
      ),
      (
        AIDevInUse(path: path, version: nil, source: .automatic, usable: true),
        "ai-dev: /usr/local/bin/ai-dev (version unknown, found automatically)",
        "ai-dev: /usr/local/bin/ai-dev (versión desconocida, encontrado automáticamente)"
      ),
      (
        AIDevInUse(path: path, version: nil, source: .manual(path: path), usable: true),
        "ai-dev: /usr/local/bin/ai-dev (version unknown, set by hand)",
        "ai-dev: /usr/local/bin/ai-dev (versión desconocida, fijado a mano)"
      ),
      (nil, "ai-dev: not found", "ai-dev: no encontrado"),
    ]
    for (inUse, englishText, spanishText) in cases {
      #expect(english.aiDevLine(inUse) == englishText)
      #expect(spanish.aiDevLine(inUse) == spanishText)
    }
  }

  @Test("a path over 60 characters is cut in the middle; path and version are plain text")
  func aiDevLinePath() {
    let path = "/Users/me/" + String(repeating: "x", count: 80) + "/bin/ai-dev"
    let line = english.aiDevLine(
      AIDevInUse(path: path, version: "v1\n\u{202E}%@", source: .automatic, usable: true))
    let cut = PlainText.truncatedMiddle(path, to: 60)
    #expect(cut.count == 60)
    #expect(line == "ai-dev: \(cut) (v1 %@, found automatically)")
  }

  @Test("the manual path reason, with the path verbatim")
  func manualReason() {
    let status = unknown(.manualAIDevUnusable(path: "/Users/me/my tools/ai-dev"))
    #expect(
      english.full(status)
        == "The ai-dev set by hand is missing or cannot run: /Users/me/my tools/ai-dev")
    #expect(
      spanish.full(status)
        == "El ai-dev fijado a mano no existe o no se puede ejecutar: /Users/me/my tools/ai-dev")
  }

  // MARK: spec 004

  @Test("Sugerente shows the activity verbatim, single-line, in English and Spanish")
  func suggesting() {
    let status = NEOStatus(
      state: .suggesting, featureID: "004-login", workflowState: "planned",
      detail: .suggesting(activity: "tasks"))
    #expect(english.full(status) == "004-login — next step: tasks")
    #expect(spanish.full(status) == "004-login — siguiente paso: tasks")
    let multiline = NEOStatus(
      state: .suggesting, featureID: "004-login", workflowState: "planned",
      detail: .suggesting(activity: "write\nthe tasks"))
    #expect(english.full(multiline) == "004-login — next step: write the tasks")
    #expect(spanish.full(multiline) == "004-login — siguiente paso: write the tasks")
  }

  @Test("Indispuesta names the failing check verbatim, single-line, and no feature (spec 006)")
  func unwell() {
    let status = NEOStatus(state: .unwell, detail: .unwell(checkName: "Git"))
    #expect(english.full(status) == "Environment check failing: Git")
    #expect(spanish.full(status) == "Falla una comprobación del entorno: Git")
    let multiline = NEOStatus(state: .unwell, detail: .unwell(checkName: "Codex\nSpec Kit %@"))
    #expect(english.full(multiline) == "Environment check failing: Codex Spec Kit %@")
  }

  // MARK: spec 006

  @Test("the texts that name one of several features say how many more there are")
  func others() {
    var waiting = NEOStatus(
      state: .awaitingReview, featureID: "004 %@", workflowState: "implemented", others: 2)
    #expect(english.full(waiting) == "004 %@ is waiting for your review (and 2 more)")
    #expect(spanish.full(waiting) == "004 %@ espera tu revisión (y 2 más)")
    waiting.others = 0
    #expect(english.full(waiting) == "004 %@ is waiting for your review")
    var invalid = unknown(.stateInvalid(id: "f"), featureID: "f")
    invalid.others = 1
    #expect(english.full(invalid) == "The workflow state of f is invalid (and 1 more)")
    #expect(spanish.full(invalid) == "El estado de workflow de f no es válido (y 1 más)")
  }

  @Test("idle with a project and no feature chosen names none")
  func idleProject() {
    #expect(english.full(NEOStatus(state: .idle)) == "Nothing needs your attention")
    #expect(spanish.full(NEOStatus(state: .idle)) == "Nada necesita tu atención")
  }

  @Test("Celebración, in English and Spanish")
  func celebrating() {
    let status = NEOStatus(state: .celebrating, featureID: "004-login", workflowState: "approved")
    #expect(english.full(status) == "004-login — approved by a person")
    #expect(spanish.full(status) == "004-login — aprobada por una persona")
  }

  @Test(
    "the agent states have texts in English and Spanish, though the app cannot reach them yet",
    arguments: [
      (
        NEOState.worried, "004-login — the agent run failed",
        "004-login — falló la ejecución del agente"
      ),
      (.working, "004-login — an agent is working", "004-login — un agente está trabajando"),
      (.satisfied, "004-login — the agent finished", "004-login — el agente terminó"),
    ])
  func agentStates(state: NEOState, englishText: String, spanishText: String) {
    let status = NEOStatus(state: state, featureID: "004-login", workflowState: "tasked")
    #expect(english.full(status) == englishText)
    #expect(spanish.full(status) == spanishText)
  }

  @Test("notifications, in English and Spanish (spec 007 contracts/ui-surface.md)")
  func notifications() {
    let one = NotificationSubject.reviews(project: "/p", features: ["004-login"])
    #expect(
      english.notification(one) == .init(title: "Waiting for your review", body: "004-login"))
    #expect(spanish.notification(one) == .init(title: "Espera tu revisión", body: "004-login"))
    let three = NotificationSubject.reviews(project: "/p", features: ["a", "b", "c"])
    #expect(english.notification(three).body == "a and 2 more")
    #expect(spanish.notification(three).body == "a y 2 más")
    let run = NotificationSubject.agentRunFailed(project: "/p")
    #expect(
      english.notification(run)
        == .init(title: "The agent run failed", body: "Open NEO to see the project"))
    #expect(
      spanish.notification(run)
        == .init(title: "Falló la ejecución del agente", body: "Abre NEO para ver el proyecto"))
  }

  @Test("hostile and very long ids in a notification: plain, on one line, with what follows whole")
  func hostileNotifications() {
    let hostile = "%@ %n\u{202E}<b>x</b>\n[a](https://x.test)\0"
    let text = english.notification(.reviews(project: "/p", features: [hostile, "b"]))
    #expect(text.body == PlainText.singleLine(hostile) + " and 1 more")
    #expect(!text.body.contains { $0.isNewline } && !text.body.contains("\u{202E}"))
    let long = "start" + String(repeating: "x", count: 5000) + "end"
    let cut = english.notification(.reviews(project: "/p", features: [long, "b", "c"])).body
    #expect(cut.hasPrefix("start") && cut.hasSuffix("end and 2 more") && cut.contains("…"))
    #expect(cut.count == StatusText.notificationIDLimit + " and 2 more".count)
  }

  // MARK: Decisions (spec 008 contracts/ui-surface.md)

  @Test("the dialog's texts, with what ai-dev writes and does not verify (FR-008)")
  @MainActor func decisionTexts() async {
    let english = DecisionRig(saved: ["/p": "ana"])
    await english.open()
    #expect(english.model.title == "Approve this step?")
    #expect(
      english.model.facts.map(\.text) == ["p — /p", "a", "Planned (planned) → Tasked (tasked)"])
    #expect(english.model.originText == "Saved for this project")
    #expect(
      english.model.notice
        == "ai-dev will write the approver and the reason in this project. It does not verify who you are."
    )
    let spanish = DecisionRig(bundle: TestBundles.spanish)
    await spanish.open()
    #expect(spanish.model.title == "¿Aprobar este paso?")
    #expect(spanish.model.originText == "De git")
    #expect(
      spanish.model.notice
        == "ai-dev escribirá el aprobador y el motivo en este proyecto. No comprueba quién eres.")
  }

  @Test("why Confirm is not available, in English and Spanish")
  @MainActor func decisionBlocked() async {
    for (bundle, state, unreadable, noAIDev) in [
      (
        TestBundles.english,
        "This feature is now Tasked (tasked). Close this and decide again.",
        "NEO cannot read this feature now.", "NEO does not know which ai-dev to use."
      ),
      (
        TestBundles.spanish,
        "Esta feature está ahora en Con tareas (tasked). Cierra esto y vuelve a decidir.",
        "NEO no puede leer esta feature ahora.", "NEO no sabe qué ai-dev usar."
      ),
    ] {
      let rig = DecisionRig(bundle: bundle)
      await rig.open()
      #expect(rig.model.blockedText == nil)
      rig.publish(.tasked)
      #expect(rig.model.blockedText == state)
      rig.service.publish(project: nil)
      #expect(rig.model.blockedText == unreadable)
      // Back to the state shown: the dialog is true again.
      rig.publish(.planned)
      #expect(rig.model.canConfirm)
      rig.service.snapshot.inUse = nil
      #expect(rig.model.blockedText == noAIDev)
      #expect(rig.model.commandText == noAIDev)
      rig.service.snapshot.inUse = AIDevInUse(
        path: "/gone", version: nil, source: .manual(path: "/gone"), usable: false)
      #expect(rig.model.blockedText == noAIDev && !rig.model.canConfirm)
    }
  }

  @Test("every result: its title, ai-dev's data, and its warnings verbatim (FR-012 to FR-014)")
  @MainActor func decisionResults() async {
    for (bundle, applied, refused, unknown, unknownBody, notRun, notRunBody) in [
      (
        TestBundles.english, "Applied", "Not applied", "Result unknown",
        "ai-dev did not give a clear answer. The decision may or may not have been recorded.",
        "Not run", "ai-dev could not be started. Nothing was changed."
      ),
      (
        TestBundles.spanish, "Aplicado", "No aplicado", "Resultado desconocido",
        "ai-dev no dio una respuesta clara. La decisión puede haberse registrado o no.",
        "No se ejecutó", "No se pudo iniciar ai-dev. No ha cambiado nada."
      ),
    ] {
      let text = StatusText(bundle: bundle)
      let change = "\(text.name(.planned)) → \(text.name(.tasked))"
      #expect(text.result(DecisionRig.applied().verdict) == .init(title: applied, lines: [change]))
      #expect(
        text.result(DecisionRig.refused(.artifactsMissing, missing: ["plan.md", "x\n.md"]).verdict)
          == .init(
            title: refused,
            lines: [
              text.name(GateReport.Outcome.artifactsMissing), change,
              "\(text.localized("panel.missingArtifact")): plan.md",
              "\(text.localized("panel.missingArtifact")): x .md",
            ]))
      #expect(text.result(.unknown) == .init(title: unknown, lines: [unknownBody]))
      #expect(text.result(.notRun) == .init(title: notRun, lines: [notRunBody]))
    }
    for outcome in [
      GateReport.Outcome.transitionInvalid, .stateConflict, .persistenceFailed, .artifactsMissing,
      .targetUnsupported, .featureUnknown, .stateInvalid, .transitionApplied,
    ] {
      for bundle in [TestBundles.english, TestBundles.spanish] {
        let name = StatusText(bundle: bundle).name(outcome)
        #expect(name.hasSuffix(" (\(outcome.rawValue))") && !name.hasPrefix("gate."))
      }
    }
    let rig = DecisionRig()
    rig.decisions.result = DecisionRig.refused(
      .persistenceFailed, warnings: "ai-dev: warning: disk\u{202E} full\n")
    await rig.open()
    rig.model.confirm()
    #expect(await eventually { rig.model.warnings != nil })
    #expect(rig.model.warnings == "ai-dev: warning: disk  full")
    rig.model.close()
    rig.decisions.result = DecisionRig.applied()
    await rig.open()
    rig.model.confirm()
    #expect(await eventually { rig.model.verdict != nil })
    #expect(rig.model.warnings == nil)
  }
}
