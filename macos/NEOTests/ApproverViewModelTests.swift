import AppKit
import Foundation
import NEOCore
import Testing

@testable import NEO

/// `ApproverViewModel` on fakes, project `/p`.
@MainActor
struct ApproverRig {
  let service = FakeObservationService(
    target: ObservationTarget(projectPath: "/p", featureID: "a"))
  let preferences: FakeApproverPreferences
  let gitGate = TestGate()
  let model: ApproverViewModel

  init(
    saved: [String: String] = [:], git: String? = "git@example.invalid",
    bundle: Bundle = TestBundles.english
  ) {
    preferences = FakeApproverPreferences(saved)
    let gate = gitGate
    model = ApproverViewModel(
      service: service, preferences: preferences,
      approvers: ApproverSource(preferences: preferences) { _ in
        await gate.pass()
        return git
      }, text: StatusText(bundle: bundle))
  }

  @discardableResult
  func open() async -> Bool {
    let opened = model.open(onClose: {})
    return await eventually { !model.isReading } && opened
  }
}

/// Spec 008 US3 and FR-021: the menu's dialog for the approver of the project.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct ApproverViewModelTests {
  @Test("it shows the project, the approver and where it comes from, in both languages")
  func shows() async {
    for (bundle, title, git, saved, none) in [
      (
        TestBundles.english, "Approver of this project", "From git", "Saved for this project",
        "Type who approves"
      ),
      (
        TestBundles.spanish, "Aprobador de este proyecto", "De git", "Guardado para este proyecto",
        "Escribe quién aprueba"
      ),
    ] {
      let fromGit = ApproverRig(bundle: bundle)
      await fromGit.open()
      #expect(fromGit.model.title == title)
      #expect(fromGit.model.projectText == "p — /p")
      #expect(fromGit.model.name == "git@example.invalid" && fromGit.model.originText == git)
      #expect(!fromGit.model.offersGit)
      let fromNEO = ApproverRig(saved: ["/p": "ana"], bundle: bundle)
      await fromNEO.open()
      #expect(fromNEO.model.name == "ana" && fromNEO.model.originText == saved)
      #expect(fromNEO.model.offersGit)
      let nobody = ApproverRig(git: nil, bundle: bundle)
      await nobody.open()
      #expect(nobody.model.name == "" && nobody.model.originText == none)
      #expect(!nobody.model.canSave)
    }
  }

  @Test("Save keeps what was typed, only for this project; Cancel and closing keep nothing")
  func saves() async {
    let rig = ApproverRig(saved: ["/q": "bob"])
    var closes = 0
    #expect(rig.model.open(onClose: { closes += 1 }))
    #expect(await eventually { !rig.model.isReading })
    rig.model.type(" ana ")
    #expect(rig.model.originText == "Save keeps it for this project")
    rig.model.close()
    #expect(!rig.model.isOpen && closes == 1)
    #expect(rig.preferences.saved == ["/q": "bob"])
    await rig.open()
    #expect(rig.model.name == "git@example.invalid")
    rig.model.type(" ana ")
    rig.model.save()
    #expect(!rig.model.isOpen)
    #expect(rig.preferences.saved == ["/p": "ana", "/q": "bob"])
    // Closed, nothing works.
    rig.model.type("eva")
    rig.model.save()
    rig.model.useGit()
    rig.model.close()
    #expect(rig.preferences.saved == ["/p": "ana", "/q": "bob"])
    #expect(closes == 1)
  }

  @Test("an empty approver is not saved", arguments: ["", "  ", "\n\u{2028}"])
  func empty(name: String) async {
    let rig = ApproverRig(saved: ["/p": "ana"])
    await rig.open()
    rig.model.type(name)
    #expect(!rig.model.canSave)
    rig.model.save()
    #expect(rig.model.isOpen)
    #expect(rig.preferences.saved == ["/p": "ana"])
  }

  @Test("Save without a change saves nothing: git's own value stays git's")
  func unchanged() async {
    let rig = ApproverRig()
    await rig.open()
    rig.model.save()
    #expect(!rig.model.isOpen)
    #expect(rig.preferences.saved.isEmpty)
  }

  @Test("Use Git's Value shows it, and only Save forgets the saved one")
  func usesGit() async {
    let rig = ApproverRig(saved: ["/p": "ana"])
    await rig.open()
    rig.model.useGit()
    #expect(await eventually { !rig.model.isReading })
    #expect(rig.model.name == "git@example.invalid" && rig.model.originText == "From git")
    #expect(!rig.model.offersGit)
    rig.model.close()
    #expect(rig.preferences.saved == ["/p": "ana"])
    await rig.open()
    rig.model.useGit()
    #expect(await eventually { !rig.model.isReading })
    rig.model.save()
    #expect(rig.preferences.saved.isEmpty)
    // Typing after it is a value of the user again.
    let typed = ApproverRig(saved: ["/p": "ana"])
    await typed.open()
    typed.model.useGit()
    #expect(await eventually { !typed.model.isReading })
    typed.model.type("eva")
    #expect(typed.model.originText == "Save keeps it for this project" && typed.model.offersGit)
    typed.model.save()
    #expect(typed.preferences.saved == ["/p": "eva"])
  }

  @Test("git's value, changed and written again, is git's: Save forgets the saved one")
  func gitAgain() async {
    let rig = ApproverRig(saved: ["/p": "ana"])
    await rig.open()
    rig.model.useGit()
    #expect(await eventually { !rig.model.isReading })
    rig.model.type("git@example.invalidx")
    rig.model.type("git@example.invalid")
    #expect(rig.model.originText == "From git")
    rig.model.save()
    #expect(rig.preferences.saved.isEmpty)
  }

  @Test("without a value in git, the dialog says so, and Save can still forget the saved one")
  func gitHasNone() async {
    for (bundle, text) in [
      (TestBundles.english, "Git has no value for this project"),
      (TestBundles.spanish, "Git no tiene ningún valor para este proyecto"),
    ] {
      let rig = ApproverRig(saved: ["/p": "ana"], git: nil, bundle: bundle)
      await rig.open()
      rig.model.useGit()
      #expect(await eventually { !rig.model.isReading })
      #expect(rig.model.name == "" && rig.model.originText == text)
      #expect(rig.model.canSave)
      rig.model.save()
      #expect(rig.preferences.saved.isEmpty)
    }
  }

  @Test("a late answer never replaces what the user typed, nor reaches the next dialog")
  func lateAnswer() async {
    let rig = ApproverRig()
    rig.gitGate.close()
    #expect(rig.model.open(onClose: {}))
    #expect(rig.model.isReading && rig.model.originText == "Reading…" && !rig.model.canSave)
    rig.model.type("eva")
    #expect(rig.model.canSave)
    rig.gitGate.open()
    #expect(await eventually { !rig.model.isReading })
    #expect(rig.model.name == "eva")
    rig.model.close()

    rig.gitGate.close()
    #expect(rig.model.open(onClose: {}))
    rig.model.close()
    rig.preferences.setApprover("ana", forProject: "/p")
    await rig.open()
    rig.gitGate.open()
    try? await Task.sleep(for: .milliseconds(30))
    #expect(rig.model.name == "ana")

    // The same while git's value is being read, after Use Git's Value.
    rig.gitGate.close()
    rig.model.useGit()
    #expect(rig.model.isReading && !rig.model.canSave)
    rig.model.type("eva")
    rig.gitGate.open()
    try? await Task.sleep(for: .milliseconds(30))
    #expect(rig.model.name == "eva")
  }

  @Test("it does not open without a project or twice, and closes when another project is chosen")
  func opensOnce() async {
    let rig = ApproverRig()
    rig.service.snapshot.target = ObservationTarget(projectPath: nil, featureID: "a")
    #expect(!rig.model.open(onClose: {}))
    rig.service.snapshot.target = ObservationTarget(projectPath: "/p", featureID: "a")
    #expect(await rig.open())
    #expect(!rig.model.open(onClose: {}))
    rig.model.type("ana")
    // Another feature of the same project does not matter.
    rig.service.snapshot.target = ObservationTarget(projectPath: "/p", featureID: "b")
    try? await Task.sleep(for: .milliseconds(30))
    #expect(rig.model.isOpen)
    rig.service.snapshot.target = ObservationTarget(projectPath: "/q", featureID: "b")
    rig.model.save()
    #expect(rig.preferences.saved.isEmpty)
    #expect(await eventually { !rig.model.isOpen })
  }

  @Test("its window: Return saves, Escape cancels, and the panel is hidden meanwhile")
  func window() async throws {
    let rig = ApproverRig()
    let neo = NEOViewModel(
      service: rig.service, screens: FakeScreens([FakeScreens.fourteenInch]), events: nil,
      text: StatusText(bundle: TestBundles.english))
    let panel = PanelViewModel(
      service: rig.service, guide: FakeGuide(), neo: neo, dialogs: FakeDialogs(),
      decisions: FakeDecisions(), effects: FakeEffects(),
      text: StatusText(bundle: TestBundles.english))
    let dialog = PanelHidingApprover(dialog: rig.model, panel: panel)
    let controller = DialogWindowController(
      model: rig.model, near: { FakeScreens.fourteenInch.frame },
      takeKeyboard: { $0.orderFrontRegardless() })
    let window = controller.window
    func press(_ characters: String, _ keyCode: UInt16) throws {
      let event = try #require(
        NSEvent.keyEvent(
          with: .keyDown, location: .zero, modifierFlags: [],
          timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
          context: nil, characters: characters, charactersIgnoringModifiers: characters,
          isARepeat: false, keyCode: keyCode))
      if !window.performKeyEquivalent(with: event) { window.sendEvent(event) }
    }
    #expect(dialog.open(onClose: {}))
    #expect(panel.isDialogOpen)
    #expect(!dialog.open(onClose: {}))
    #expect(await eventually { window.isVisible })
    #expect(window.title == "Approver of this project")
    rig.model.type("ana")
    try press("\u{1B}", 53)
    #expect(!rig.model.isOpen && !panel.isDialogOpen)
    #expect(rig.preferences.saved.isEmpty)
    #expect(await eventually { !window.isVisible && !controller.hasContent })

    #expect(dialog.open(onClose: {}))
    #expect(await eventually { window.isVisible })
    rig.model.type("ana")
    // macOS draws the button, and its key, a moment after the dialog changes.
    #expect(
      await eventually {
        if rig.model.isOpen { try? press("\r", 36) }
        return !rig.model.isOpen
      })
    #expect(rig.preferences.saved == ["/p": "ana"])
    #expect(!panel.isDialogOpen)
  }
}
