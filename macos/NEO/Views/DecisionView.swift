import NEOCore
import SwiftUI

/// The decision's dialog (spec 008 contracts/ui-surface.md). Every text is a plain string. Its Confirm button is
/// the only place of NEO that runs a decision (gate G5).
struct DecisionView: View {
  private enum Field { case approver, reason }

  let model: DecisionViewModel
  @FocusState private var focus: Field?

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      facts
      switch model.phase {
      case .closed: EmptyView()
      case .editing: editing
      case .running: running
      case .finished: result
      }
    }
    .padding(20)
    .frame(width: 480, alignment: .leading)
    .fixedSize(horizontal: false, vertical: true)
  }

  private var facts: some View {
    Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 4) {
      ForEach(Array(model.facts.enumerated()), id: \.offset) { _, fact in
        GridRow {
          Text(verbatim: fact.label).foregroundStyle(.secondary)
          Text(verbatim: fact.text)
        }
        .accessibilityElement(children: .combine)
      }
    }
  }

  // MARK: Editing

  @ViewBuilder private var editing: some View {
    field(
      model.approverLabel, .approver, model.approver, model.typeApprover, note: model.originText)
    field(model.reasonLabel, .reason, model.reason, model.typeReason, note: nil)
    command
    Text(verbatim: model.notice)
      .font(.callout)
    HStack(alignment: .firstTextBaseline) {
      if let blocked = model.blockedText {
        Label {
          Text(verbatim: blocked)
        } icon: {
          Image(systemName: "exclamationmark.triangle")
        }
        .font(.callout)
      }
      Spacer()
      Button {
        model.close()
      } label: {
        Text(verbatim: model.cancelTitle)
      }
      Button {
        model.confirm()
      } label: {
        Text(verbatim: "\(model.confirmTitle) ⌘↩")
      }
      // Never the default button: Return alone runs nothing (FR-007).
      .keyboardShortcut(.return, modifiers: .command)
      .disabled(!model.canConfirm)
      .accessibilityLabel(Text(verbatim: model.confirmTitle))
      .accessibilityHint(Text(verbatim: model.blockedText ?? ""))
    }
    .onAppear { focus = .reason }
    // Nobody is known: that is the first thing to write.
    .onChange(of: model.startsAtApprover) {
      if model.startsAtApprover, model.reason.isEmpty { focus = .approver }
    }
  }

  private func field(
    _ label: String, _ field: Field, _ value: String,
    _ change: @escaping @MainActor (String) -> Void,
    note: String?
  ) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(verbatim: label).foregroundStyle(.secondary)
        .accessibilityHidden(true)
      // An empty title: macOS would show it again inside the empty field.
      TextField(text: Binding(get: { value }, set: change)) { Text(verbatim: "") }
        .labelsHidden()
        .textFieldStyle(.roundedBorder)
        .focused($focus, equals: field)
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityHint(Text(verbatim: note ?? ""))
      if let note {
        Text(verbatim: note).font(.caption).foregroundStyle(.secondary)
      }
    }
  }

  private var command: some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(verbatim: model.commandLabel).foregroundStyle(.secondary)
      ViewThatFits(in: .vertical) {
        commandText
        ScrollView { commandText }
      }
      .frame(maxHeight: 140)
      .background(
        Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 5)
      )
      .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color(nsColor: .separatorColor)))
    }
  }

  private var commandText: some View {
    Text(verbatim: model.commandText)
      .font(model.command == nil ? .callout : .system(.callout, design: .monospaced))
      .textSelection(.enabled)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(8)
  }

  // MARK: Running and the result

  @ViewBuilder private var running: some View {
    command
    HStack(spacing: 8) {
      ProgressView().controlSize(.small)
      Text(verbatim: model.runningText)
    }
    .accessibilityElement(children: .combine)
    .onAppear { announce(model.runningText) }
  }

  @ViewBuilder private var result: some View {
    if let result = model.result, let verdict = model.verdict {
      Label {
        Text(verbatim: result.title)
      } icon: {
        Image(systemName: symbol(verdict))
      }
      .font(.title3.weight(.semibold))
      ForEach(Array(result.lines.enumerated()), id: \.offset) { _, line in
        Text(verbatim: line).textSelection(.enabled)
      }
      Text(verbatim: model.stateNow)
      if let warnings = model.warnings {
        VStack(alignment: .leading, spacing: 3) {
          Text(verbatim: model.warningsLabel).foregroundStyle(.secondary)
          ViewThatFits(in: .vertical) {
            warningsText(warnings)
            ScrollView { warningsText(warnings) }
          }
          .frame(maxHeight: 140)
        }
      }
      HStack {
        Spacer()
        Button {
          model.close()
        } label: {
          Text(verbatim: model.closeTitle)
        }
        .keyboardShortcut(.defaultAction)
      }
      .onAppear { announce(([result.title] + result.lines).joined(separator: ". ")) }
    }
  }

  private func warningsText(_ warnings: String) -> some View {
    Text(verbatim: warnings)
      .font(.system(.callout, design: .monospaced))
      .textSelection(.enabled)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func announce(_ text: String) {
    AccessibilityNotification.Announcement(text).post()
  }

  private func symbol(_ verdict: GateRun.Verdict) -> String {
    switch verdict {
    case .applied: "checkmark.circle.fill"
    case .notApplied: "xmark.octagon.fill"
    case .unknown: "questionmark.circle"
    case .notRun: "nosign"
    }
  }
}
