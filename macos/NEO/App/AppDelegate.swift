import AIDevClient
import AppKit
import NEOCore

/// The composition root (ADR-007, spec 003 FR-026): it creates NEO's objects, connects them, and
/// starts and stops them. It holds no state of its own and has no menu, dialog or presentation code.
/// The only closures left adapt `AIDevClient`'s methods to the refresher's initializer.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  private var windowController: NotchWindowController?
  private var bubbleController: BubbleWindowController?
  private var panelController: PanelWindowController?
  private var decisionController: DialogWindowController?
  private var approverController: DialogWindowController?
  private var refresher: StatusRefresher?
  private var viewModel: NEOViewModel?

  func applicationWillFinishLaunching(_ notification: Notification) {
    if AppEnvironment.isTestHost(ProcessInfo.processInfo.environment) {
      Log.app.info("Running as the test host of NEOTests; launch checks skipped")
      return
    }
    if SingleInstance.shouldQuitAtLaunch() {
      Log.app.notice("Another NEO is already running; this instance quits")
      NSApplication.shared.terminate(nil)
      return
    }
    let settings = ObservationSettings()
    // The stored manual path applies before the first observation (spec 002 US3).
    let client = AIDevClient(locator: AIDevLocator(manualPath: settings.manualAIDevPath))
    let live = LiveUpdater(client: client)
    let events = SystemEventsAdapter()
    let refresher = StatusRefresher(
      preferences: settings, observe: { target in await client.observe(target) }, live: live,
      applyAIDevPath: { path in await client.setManualPath(path) }, events: events)
    self.refresher = refresher
    let viewModel = NEOViewModel(service: refresher, screens: LiveScreens(), events: events)
    self.viewModel = viewModel
    let guide = GuideReader(
      observation: { refresher.snapshot },
      read: { project, id in await client.guide(project: project, featureID: id) })
    let approverSettings = ApproverSettings()
    let git = GitIdentity()
    let approvers = ApproverSource(
      preferences: approverSettings, gitEmail: { project in await git.userEmail(in: project) })
    let decisions = DecisionViewModel(
      service: refresher,
      decisions: DecisionService(
        refresher: refresher,
        run: { command, project in await client.run(command, project: project) }),
      preferences: approverSettings, approvers: approvers)
    decisionController = DialogWindowController(
      model: decisions, near: { viewModel.placement?.windowFrame })
    let approver = ApproverViewModel(
      service: refresher, preferences: approverSettings, approvers: approvers)
    approverController = DialogWindowController(
      model: approver, near: { viewModel.placement?.windowFrame })
    let dialogs = TargetDialogs()
    let panelViewModel = PanelViewModel(
      service: refresher, guide: guide, neo: viewModel, dialogs: dialogs, decisions: decisions,
      effects: AppKitEffects())
    let keyboard = KeyboardReturn()
    panelController = PanelWindowController(viewModel: panelViewModel, keyboard: keyboard)
    let shortcut = ShortcutViewModel(
      preferences: ShortcutSettings(), hotKey: PanelHotKey { panelViewModel.toggle() },
      dialog: ShortcutDialog(), panel: panelViewModel)
    // Before NEO finishes launching, to receive the click that opened it (spec 007 research N3).
    let notificationCenter = SystemNotifications(keyboard: keyboard)
    notificationCenter.connect()
    let notifications = NotificationsViewModel(
      service: refresher, preferences: NotificationSettings(), center: notificationCenter,
      panel: panelViewModel,
      text: StatusText())
    let menuViewModel = MenuViewModel(
      service: refresher, preferences: settings,
      dialogs: PanelHidingDialogs(dialogs: dialogs, panel: panelViewModel),
      effects: AppKitEffects(), panel: panelViewModel, shortcut: shortcut,
      approver: PanelHidingApprover(dialog: approver, panel: panelViewModel),
      notifications: notifications)
    let bubbleViewModel = BubbleViewModel(neo: viewModel, isPanelOpen: { panelViewModel.isOpen })
    bubbleController = BubbleWindowController(viewModel: bubbleViewModel)
    windowController = NotchWindowController(
      viewModel: viewModel, menuViewModel: menuViewModel, bubbleViewModel: bubbleViewModel,
      panelViewModel: panelViewModel)
    // NEO appears with the *Unknown* face at once, then shows each status ai-dev reports (US3).
    viewModel.start()
    shortcut.restore()
    refresher.start()
  }

  /// Spec 002 FR-011: no child process of NEO outlives it. Synchronous, so it runs before the app
  /// exits; each child gets SIGTERM, and `ai-dev watch` answers it by exiting.
  func applicationWillTerminate(_ notification: Notification) {
    refresher?.stop()
    viewModel?.stop()
    ChildProcessRegistry.shared.terminateAll()
  }
}
